# ? ---------------------------------
# ! BezierCurve node
# ? ---------------------------------

mutable struct BezierControlPoints
    values::Vector{Vec3D}
    BezierControlPoints() = new(Vector{Vec3D}())
end

struct BezierCurveDrawData
    handle::BezierHandle
    colors::Vector{UInt32}
    style::UInt8
    size::Float32
end

function get_property_hint(::BezierCurveDrawData, s::Symbol)::Union{PropertyHint, Nothing}
    s == :colors && return PropertyHintColor()
    s == :style && return PropertyHintSlider(1, _LINE_STYLE_COUNT)
    s == :size && return PropertyHintSlider(0, 10)
    return nothing
end

function rerender_node(data::BezierCurveDrawData, renderers::Dict{DataType, Renderer})
    bezier_renderer::BezierRenderer = renderers[BezierRenderer]::BezierRenderer
    update_colors!(bezier_renderer, data.handle, data.colors)
    update_size!(bezier_renderer, data.handle, data.size)
    update_style!(bezier_renderer, data.handle, data.style)
end

function reconstruct_node(data::BezierCurveDrawData, p::Dict{Symbol, Any})::BezierCurveDrawData
    return BezierCurveDrawData(
        data.handle,
        get(p, :colors, data.colors),
        get(p, :style, data.style),
        get(p, :size, data.size)
    )
end

function convert_callback_result(b::BezierControlPoints, coords)
    Base.resize!(b.values, length(coords))
    index = 1
    for coord in coords
        @inbounds b.values[index] = length(coord) >= 3 ? Vec3D(coord[1], coord[2], coord[3]) : Vec3D(coord[1], coord[2], 0.0)
        index += 1
    end
    return b
end
convert_callback_result(b::BezierControlPoints, ::Nothing) = (empty!(b.values); b)

function render_node(b::BezierControlPoints, data::BezierCurveDrawData, renderers::Dict{DataType,Renderer}, id::UInt32)::BezierCurveDrawData
    bezier_renderer::BezierRenderer = renderers[BezierRenderer]
    if is_null(data.handle)
        handle = add!(bezier_renderer, b.values, data.colors, data.style, data.size)
        return BezierCurveDrawData(handle, data.colors, data.style, data.size)
    else
        update_coords!(bezier_renderer, data.handle, b.values)
        return data
    end
end

# callback returns the control points (3k + 1 of them, or 2 / 3).
# color: one color, or several of which the first is used at the start and the last at the end.
# size: half width in pixels, as for lines.
function BezierCurve(callback::Function, parents::Union{Vector{NodeHandle},Nothing}=nothing, color_style::Union{Nothing,String}=nothing;
    color="c", style="-", size=5.0f0)::NodeHandle
    (c, s) = parse_line_colors_style(color_style, color, style)
    draw_data = BezierCurveDrawData(BezierHandle(), c, s, Float32(size))
    return add_node!(callback, BezierControlPoints(); draw_data=draw_data, parents=parents)
end

# The parents' values, in order, are the control points (e.g. Points).
BezierCurve(parents::Vector{NodeHandle}, color_style::Union{Nothing,String}=nothing;
    color="c", style="-", size=5.0f0)::NodeHandle =
BezierCurve(_deps_collect, parents, color_style; color=color, style=style, size=size)

export BezierCurve
