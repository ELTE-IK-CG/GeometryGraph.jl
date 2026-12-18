const _BEZIER_SAMPLES::Int  = 32
const _BEZIER_JOINED_PREV::UInt32 = 0x80
const _BEZIER_JOINED_NEXT::UInt32 = 0x40

const _BEZIER_ARC_CURVES_PER_GROUP::Int = 8

const _BEZIER_DIRTY_POSITIONS::UInt8 = 1 << 0
const _BEZIER_DIRTY_COLORS::UInt8    = 1 << 1
const _BEZIER_DIRTY_STYLES::UInt8    = 1 << 2
const _BEZIER_DIRTY_LAYOUT::UInt8    = 1 << 3
const _BEZIER_DIRTY_ALL::UInt8       = 0x0f

# ? ---------------------------------
# ! BezierHandle
# ? ---------------------------------

struct BezierHandle
    value::UInt32
    BezierHandle() = new(0)
    BezierHandle(value::UInt32) = new(value)
end

is_null(handle::BezierHandle)::Bool = handle.value == 0

export BezierHandle

# ? ---------------------------------
# ! Chain and group
# ? ---------------------------------

mutable struct _BezierChain
    points::Vector{Vec3F}
    color0::UInt32
    color1::UInt32
    style::UInt8
    size::Float32
    handle::UInt32
end

@inline _cubic_count(chain::_BezierChain)::Int = div(length(chain.points) - 1, 3)

@inline function _bezier_style_word(chain::_BezierChain)::UInt32
    quarter_pixels = UInt32(round(clamp(chain.size * 4.0f0, 0.0f0, 255.0f0)))
    return (quarter_pixels << 24) | UInt32(chain.style)
end

mutable struct _BezierGroup
    chains::Vector{Vector{_BezierChain}}
    style_first::Vector{Int}
    style_count::Vector{Int}
    dirty::UInt8
    curve_count::Int
    capacity::Int

    cubics::Vector{Mat4x3}
    colors::Vector{UVec2}
    styles::Vector{UInt32}

    cubic_buffer::MappedBuffer{Mat4x3}
    color_buffer::MappedBuffer{UVec2}
    style_buffer::MappedBuffer{UInt32}

    local_arcs::Buffer{Float32}
    curve_lengths::Buffer{Float32}
    chain_offsets::Buffer{Float32}

    function _BezierGroup()
        return new([_BezierChain[] for _ in 1:_LINE_STYLE_COUNT], zeros(Int, _LINE_STYLE_COUNT), zeros(Int, _LINE_STYLE_COUNT), 0x00, 0, 0,
            Mat4x3[], UVec2[], UInt32[],
            MappedBuffer{Mat4x3}(), MappedBuffer{UVec2}(), MappedBuffer{UInt32}(),
            Buffer{Float32}(), Buffer{Float32}(), Buffer{Float32}())
    end
end

function _destroy_group!(self::_BezierGroup)::Nothing
    destroy!(self.cubic_buffer)
    destroy!(self.color_buffer)
    destroy!(self.style_buffer)
    destroy!(self.local_arcs)
    destroy!(self.curve_lengths)
    destroy!(self.chain_offsets)
    return nothing
end

function _lock_group!(self::_BezierGroup)::Nothing
    lock(self.cubic_buffer)
    lock(self.color_buffer)
    lock(self.style_buffer)
    return nothing
end

function _mix_packed_color(a::UInt32, b::UInt32, t::Float32)::UInt32
    result = UInt32(0)
    for shift in (0, 8, 16, 24)
        ca = Float32((a >> shift) & 0xff)
        cb = Float32((b >> shift) & 0xff)
        result |= UInt32(round(clamp(ca + (cb - ca) * t, 0.0f0, 255.0f0))) << shift
    end
    return result
end

@inline _bezier_capacity(count::Int)::Int = max(64, nextpow(2, max(count, 1)))

function _reserve_group!(self::_BezierGroup)::Nothing
    self.curve_count <= self.capacity && return nothing
    capacity = _bezier_capacity(self.curve_count)
    reserve!(self.cubic_buffer, capacity, 0)
    reserve!(self.color_buffer, capacity, 0)
    reserve!(self.style_buffer, capacity, 0)
    reserve!(self.local_arcs, capacity * _BEZIER_SAMPLES, 0)
    reserve!(self.curve_lengths, capacity, 0)
    reserve!(self.chain_offsets, capacity, 0)
    self.capacity = capacity
    self.dirty = _BEZIER_DIRTY_ALL
    return nothing
end

function _upload!(buffer::MappedBuffer{T}, data::Vector{T})::Nothing where {T}
    isempty(data) && return nothing
    wait(buffer)
    copyto!(buffer._mapped, 1, data, 1, length(data))
    return nothing
end

function _flush_group!(self::_BezierGroup)::Nothing
    self.dirty == 0 && return nothing

    if self.dirty & _BEZIER_DIRTY_LAYOUT != 0
        curve_count = 0
        for style in 1:_LINE_STYLE_COUNT
            self.style_first[style] = curve_count
            for chain in self.chains[style]
                curve_count += _cubic_count(chain)
            end
            self.style_count[style] = curve_count - self.style_first[style]
        end
        self.curve_count = curve_count
        self.dirty |= _BEZIER_DIRTY_ALL
        _reserve_group!(self)
    end
    dirty = self.dirty

    Base.resize!(self.cubics, self.curve_count)
    Base.resize!(self.colors, self.curve_count)
    Base.resize!(self.styles, self.curve_count)

    curve_index = 0
    @inbounds for style_chains in self.chains, chain in style_chains
        cubics = _cubic_count(chain)
        style_word = _bezier_style_word(chain)
        for cubic in 1:cubics
            curve_index += 1

            if dirty & _BEZIER_DIRTY_POSITIONS != 0
                first = 3 * (cubic - 1)
                p0 = chain.points[first + 1]
                p1 = chain.points[first + 2]
                p2 = chain.points[first + 3]
                p3 = chain.points[first + 4]
                self.cubics[curve_index] = mat4x3(
                    Vec4F(p0[1], p1[1], p2[1], p3[1]),
                    Vec4F(p0[2], p1[2], p2[2], p3[2]),
                    Vec4F(p0[3], p1[3], p2[3], p3[3])
                )
            end

            if dirty & _BEZIER_DIRTY_COLORS != 0
                self.colors[curve_index] = UVec2(
                    _mix_packed_color(chain.color0, chain.color1, Float32(cubic - 1) / Float32(cubics)),
                    _mix_packed_color(chain.color0, chain.color1, Float32(cubic) / Float32(cubics))
                )
            end

            if dirty & _BEZIER_DIRTY_STYLES != 0
                joined = (cubic > 1 ? _BEZIER_JOINED_PREV : UInt32(0)) | (cubic < cubics ? _BEZIER_JOINED_NEXT : UInt32(0))
                self.styles[curve_index] = style_word | joined
            end
        end
    end

    dirty & _BEZIER_DIRTY_POSITIONS != 0 && _upload!(self.cubic_buffer, self.cubics)
    dirty & _BEZIER_DIRTY_COLORS != 0 && _upload!(self.color_buffer, self.colors)
    dirty & _BEZIER_DIRTY_STYLES != 0 && _upload!(self.style_buffer, self.styles)

    self.dirty = 0x00
    return nothing
end

# ? ---------------------------------
# ! Renderer
# ? ---------------------------------

mutable struct BezierRenderer <: Renderer
    emptyVAO::VertexArray

    arc_pass::Pipeline
    chain_scan_pass::Pipeline

    solid_opaque::Pipeline
    solid_transparent::Pipeline
    pattern_opaque::Vector{Pipeline}
    pattern_behind_opaque::Vector{Pipeline}
    pattern_transparent::Vector{Pipeline}

    group::_BezierGroup

    handle_map::Vector{Tuple{UInt8,UInt32}}
    free_handles::Vector{UInt32}

    max_workgroups_x::Int

    function BezierRenderer(loader::PipelineLoader)
        arc_pass = create_compute_pipeline!(loader, spv"renderers/bezier/pattern/bezier_arc.comp")
        chain_scan_pass = create_compute_pipeline!(loader, spv"renderers/bezier/pattern/bezier_chain_scan.comp")

        solid_opaque = create_graphics_pipeline!(loader;
            vert = spv"renderers/bezier/solid/bezier_solid.vert",
            frag = spv"renderers/bezier/solid/bezier_solid_opaque.frag")
        solid_transparent = create_graphics_pipeline!(loader;
            vert = spv"renderers/bezier/solid/bezier_solid.vert",
            frag = spv"renderers/bezier/solid/bezier_solid_transparent.frag")

        pattern_opaque = Pipeline[]
        pattern_behind_opaque = Pipeline[]
        pattern_transparent = Pipeline[]
        for style in 1:_LINE_STYLE_COUNT
            pattern_type = GLuint(style == ARROW_REVERSED ? ARROW - 1 : style - 1)
            reversed = reinterpret(GLuint, style == ARROW_REVERSED ? -1.0f0 : 1.0f0)
            push!(pattern_opaque, create_graphics_pipeline!(loader;
                vert = spv"renderers/bezier/pattern/bezier_pattern.vert",
                frag = (spv"renderers/bezier/pattern/bezier_pattern_opaque.frag", Tuple{GLuint,GLuint}[(0, 0), (1, pattern_type), (2, reversed)])))
            push!(pattern_behind_opaque, create_graphics_pipeline!(loader;
                vert = spv"renderers/bezier/pattern/bezier_pattern.vert",
                frag = (spv"renderers/bezier/pattern/bezier_pattern_opaque.frag", Tuple{GLuint,GLuint}[(0, 1), (1, pattern_type), (2, reversed)])))
            push!(pattern_transparent, create_graphics_pipeline!(loader;
                vert = spv"renderers/bezier/pattern/bezier_pattern.vert",
                frag = (spv"renderers/bezier/pattern/bezier_pattern_transparent.frag", Tuple{GLuint,GLuint}[(0, 0), (1, pattern_type), (2, reversed)])))
        end

        (max_wg_count, _) = _get_compute_limits()

        return new(
            VertexArray(),
            arc_pass, chain_scan_pass,
            solid_opaque, solid_transparent,
            pattern_opaque, pattern_behind_opaque, pattern_transparent,
            _BezierGroup(),
            Tuple{UInt8,UInt32}[], UInt32[],
            Int(max_wg_count[1]))
    end
end

function clear!(self::BezierRenderer)::Nothing
    foreach(empty!, self.group.chains)
    self.group.dirty = _BEZIER_DIRTY_ALL
    empty!(self.handle_map)
    empty!(self.free_handles)
    return nothing
end

function destroy!(self::BezierRenderer)::Nothing
    _destroy_group!(self.group)
    destroy!(self.emptyVAO)
    return nothing
end

function _acquire_handle!(self::BezierRenderer)::BezierHandle
    if isempty(self.free_handles)
        push!(self.handle_map, (UInt8(0), UInt32(0)))
        return BezierHandle(UInt32(length(self.handle_map)))
    end
    value = pop!(self.free_handles)
    @inbounds self.handle_map[value] = (UInt8(0), UInt32(0))
    return BezierHandle(value)
end

function _resolve_chain(self::BezierRenderer, handle::BezierHandle)::_BezierChain
    value = handle.value
    checkbounds(Bool, self.handle_map, value) || throw(BoundsError(self.handle_map, value))
    @inbounds (style, chain_index) = self.handle_map[value]
    style == 0 && throw(ArgumentError("BezierRenderer: handle $(value) was removed"))
    return @inbounds self.group.chains[style][chain_index]
end

function _place_chain!(self::BezierRenderer, chain::_BezierChain)::Nothing
    chains = self.group.chains[chain.style]
    push!(chains, chain)
    self.group.dirty = _BEZIER_DIRTY_ALL
    @inbounds self.handle_map[chain.handle] = (chain.style, UInt32(length(chains)))
    return nothing
end

function _unplace_chain!(self::BezierRenderer, handle_value::UInt32)::_BezierChain
    @inbounds (style, chain_index_u) = self.handle_map[handle_value]
    chains = self.group.chains[style]
    chain_index = Int(chain_index_u)
    chain = chains[chain_index]

    last_index = length(chains)
    if chain_index != last_index
        moved = chains[last_index]
        @inbounds chains[chain_index] = moved
        @inbounds self.handle_map[moved.handle] = (style, UInt32(chain_index))
    end
    pop!(chains)
    self.group.dirty = _BEZIER_DIRTY_ALL

    @inbounds self.handle_map[handle_value] = (UInt8(0), UInt32(0))
    return chain
end

function _touch!(self::BezierRenderer, ::_BezierChain, parts::UInt8)::Nothing
    self.group.dirty |= parts
    return nothing
end

function _to_bezier_points(coords)::Vector{Vec3F}
    if Base.IteratorSize(coords) isa Base.IsInfinite
        throw(ArgumentError("BezierRenderer: control points must be finite"))
    end
    points = Vec3F[_as_vec3f(coord) for coord in coords]
    n = length(points)
    if n == 2
        a, b = points
        return Vec3F[a, a + (b - a) / 3.0f0, a + 2.0f0 * (b - a) / 3.0f0, b]
    elseif n == 3
        a, b, c = points
        return Vec3F[a, a + 2.0f0 * (b - a) / 3.0f0, c + 2.0f0 * (b - c) / 3.0f0, c]
    elseif n == 0 || (n >= 4 && (n - 1) % 3 == 0)
        return points
    end
    throw(ArgumentError("BezierRenderer: expected 2, 3 or 3k + 1 control points, got $n"))
end

_bezier_end_colors(colors::UInt32)::Tuple{UInt32,UInt32} = (colors, colors)
function _bezier_end_colors(colors)::Tuple{UInt32,UInt32}
    isempty(colors) && return (0xffffffff, 0xffffffff)
    return (UInt32(first(colors)), UInt32(last(colors)))
end

function add!(self::BezierRenderer, control_points, colors, style::UInt8, size::Float32)::BezierHandle
    handle = _acquire_handle!(self)
    (color0, color1) = _bezier_end_colors(colors)
    chain = _BezierChain(_to_bezier_points(control_points), color0, color1, style, size, handle.value)
    _place_chain!(self, chain)
    return handle
end

function remove!(self::BezierRenderer, handle::BezierHandle)::Nothing
    _resolve_chain(self, handle)
    _unplace_chain!(self, handle.value)
    push!(self.free_handles, handle.value)
    return nothing
end

function update_coords!(self::BezierRenderer, handle::BezierHandle, control_points)::Nothing
    chain = _resolve_chain(self, handle)
    points = _to_bezier_points(control_points)
    same_layout = length(points) == length(chain.points)
    chain.points = points
    _touch!(self, chain, same_layout ? _BEZIER_DIRTY_POSITIONS : _BEZIER_DIRTY_ALL)
    return nothing
end

function update_colors!(self::BezierRenderer, handle::BezierHandle, colors)::Nothing
    chain = _resolve_chain(self, handle)
    (chain.color0, chain.color1) = _bezier_end_colors(colors)
    _touch!(self, chain, _BEZIER_DIRTY_COLORS)
    return nothing
end

function update_size!(self::BezierRenderer, handle::BezierHandle, size::Float32)::Nothing
    chain = _resolve_chain(self, handle)
    chain.size = size
    _touch!(self, chain, _BEZIER_DIRTY_STYLES)
    return nothing
end

function update_style!(self::BezierRenderer, handle::BezierHandle, style::UInt8)::Nothing
    chain = _resolve_chain(self, handle)
    chain.style == style && return nothing
    _unplace_chain!(self, handle.value)
    chain.style = style
    _place_chain!(self, chain)
    return nothing
end

_has_curves(self::BezierRenderer)::Bool = self.group.curve_count > 0

function _bezier_dispatch_size(self::BezierRenderer, groups::Int)::Tuple{GLuint,GLuint,GLuint}
    y = cld(groups, self.max_workgroups_x)
    x = cld(groups, y)
    return (GLuint(x), GLuint(y), GLuint(1))
end

function pre_draw!(self::BezierRenderer, ::Camera, ::GLFWData)::Nothing
    group = self.group
    (group.dirty != 0 || _has_curves(self)) || return nothing

    @time_cpu_begin Renderer Bezier Upload
    _flush_group!(group)
    @time_cpu_end Renderer Bezier Upload

    _has_curves(self) || return nothing

    activate(self.arc_pass)
    bind_ssbo(group.cubic_buffer, 0)
    bind_ssbo(group.local_arcs, 3)
    bind_ssbo(group.curve_lengths, 4)
    glUniform(0, UInt32(group.curve_count))
    glDispatchCompute(_bezier_dispatch_size(self, cld(group.curve_count, _BEZIER_ARC_CURVES_PER_GROUP))...)
    glMemoryBarrier(GL_SHADER_STORAGE_BARRIER_BIT)

    activate(self.chain_scan_pass)
    bind_ssbo(group.style_buffer, 2)
    bind_ssbo(group.curve_lengths, 4)
    bind_ssbo(group.chain_offsets, 5)
    glUniform(0, UInt32(group.curve_count))
    glDispatchCompute(GLuint(1), GLuint(1), GLuint(1))
    glMemoryBarrier(GL_SHADER_STORAGE_BARRIER_BIT)
    return nothing
end

function _draw_styles!(self::BezierRenderer, pipelines)::Nothing
    group = self.group
    activate(self.emptyVAO)
    bind_ssbo(group.cubic_buffer, 0)
    bind_ssbo(group.color_buffer, 1)
    bind_ssbo(group.style_buffer, 2)
    bind_ssbo(group.local_arcs, 3)
    bind_ssbo(group.chain_offsets, 5)

    cull = glIsEnabled(GL_CULL_FACE) != GL_FALSE
    cull && glDisable(GL_CULL_FACE)
    segments = _BEZIER_SAMPLES - 1
    for style in 1:_LINE_STYLE_COUNT
        count = group.style_count[style]
        count == 0 && continue
        activate(pipelines(style))
        glDrawArraysInstancedBaseInstance(GL_TRIANGLE_STRIP, 0, 5, count * segments, group.style_first[style] * segments)
    end
    cull && glEnable(GL_CULL_FACE)
    return nothing
end

function draw_opaque!(self::BezierRenderer, ::Camera, ::GLFWData)::Nothing
    _has_curves(self) || return nothing
    @time_gpu_begin Renderer Bezier Opaque
    _draw_styles!(self, style -> style == SOLID ? self.solid_opaque : self.pattern_opaque[style])
    @time_gpu_end Renderer Bezier Opaque
    return nothing
end

visible_behind_opaque(self::BezierRenderer)::Bool = true
function draw_behind_opaque!(self::BezierRenderer, ::Camera, ::GLFWData)::Nothing
    _has_curves(self) || return nothing

    glEnable(GL_BLEND)
    glBlendColor(0.0, 0.0, 0.0, 0.4)
    glBlendFunc(GL_CONSTANT_ALPHA, GL_ONE_MINUS_CONSTANT_ALPHA)
    glColorMaski(1, GL_FALSE, GL_FALSE, GL_FALSE, GL_FALSE)

    @time_gpu_begin Renderer Bezier Behind-Opaque
    _draw_styles!(self, style -> self.pattern_behind_opaque[style])
    @time_gpu_end Renderer Bezier Behind-Opaque

    glColorMaski(1, GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE)
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
    glDisable(GL_BLEND)
    return nothing
end

function draw_transparent!(self::BezierRenderer, ::Camera, ::GLFWData)::Nothing
    _has_curves(self) || return nothing

    @time_gpu_begin Renderer Bezier Transparent
    _draw_styles!(self, style -> style == SOLID ? self.solid_transparent : self.pattern_transparent[style])
    @time_gpu_end Renderer Bezier Transparent

    _lock_group!(self.group)
    return nothing
end
