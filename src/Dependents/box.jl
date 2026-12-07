mutable struct Box
    ufl::Vec3F # top front left
    ufr::Vec3F # top front right
    ubr::Vec3F # top back right
    ubl::Vec3F # top back left

    dfl::Vec3F # bottom front left
    dfr::Vec3F # bottom front right
    dbr::Vec3F # bottom back right
    dbl::Vec3F # bottom back left
    internal_corners::Bool
    function Box(
        ufl::Vec3F,
        ufr::Vec3F,
        ubr::Vec3F,
        ubl::Vec3F,

        dfl::Vec3F,
        dfr::Vec3F,
        dbr::Vec3F,
        dbl::Vec3F
    )
        new(
            ufl,
            ufr,
            ubr,
            ubl,

            dfl,
            dfr,
            dbr,
            dbl,
            true
            )
    end
end

edit_node_enabled(::Box)::Bool = true

function get_property_hint(b::Box, property::Symbol)
    if property == :internal_corners
        return PropertyHintNoEdit()
    end

    if b.internal_corners
        return nothing
    else return PropertyHintNoEdit()
    end

end

mutable struct BoxDrawData
    edge_handle::LineHandle
    face_handle::UInt32
    face_color::UInt32
    edge_color::UInt32
    edge_thickness::Float32
    edge_style::UInt8
    function BoxDrawData(
        edge_handle::LineHandle = LineHandle(),
        face_handle::UInt32 = 0x00000000,
        face_color::UInt32 = get_color((1.0,1.0,1.0,1.0)),
        edge_color::UInt32 = get_color((1.0,1.0,1.0,1.0)),
        edge_thickness::Float32 = Float32(1.0),
        edge_style::UInt8 = 0x1
    )
        new(
            edge_handle,
            face_handle,
            face_color,
            edge_color,
            edge_thickness,
            edge_style
        )
    end
end

function rerender_node(dd::BoxDrawData, renderers::Dict{DataType, Renderer})
    tri_renderer::TriangleRenderer = renderers[TriangleRenderer]
    l_renderer::LineRenderer = renderers[LineRenderer]
    update_color!(tri_renderer, dd.face_handle, dd.face_color)
    update_colors!(l_renderer, dd.edge_handle, [dd.edge_color])
    update_style!(l_renderer, dd.edge_handle, dd.edge_style)
    update_size!(l_renderer, dd.edge_handle, dd.edge_thickness)
end

function render_node(b::Box, dd::BoxDrawData, renderers::Dict{DataType, Renderer}, id::UInt32)
    tri_renderer::TriangleRenderer = renderers[TriangleRenderer]
    l_renderer::LineRenderer = renderers[LineRenderer]
    tris = @SVector Vec3F[
        b.ufl, b.ubl, b.ufr, b.ufr, b.ubl, b.ubr,
        b.dfl, b.dfr, b.dbl, b.dfr, b.dbr, b.dbl,
        b.ufl, b.dfr, b.dfl, b.ufl, b.ufr, b.dfr,
        b.ubl, b.dbl, b.dbr, b.ubl, b.dbr, b.ubr,
        b.ubl, b.dfl, b.dbl, b.ubl, b.ufl, b.dfl,
        b.ubr, b.dbr, b.dfr, b.ubr, b.dfr, b.ufr,

    ]
    lines = @SVector Vec3F[
        b.ufl, b.ufr, b.ubr, b.ubl, b.ufl, Vec3FNan,
        b.dfl, b.dfr, b.dbr, b.dbl, b.dfl, Vec3FNan,
        b.dfl, b.ufl, Vec3FNan,
        b.dfr, b.ufr, Vec3FNan,
        b.dbl, b.ubl, Vec3FNan,
        b.dbr, b.ubr, Vec3FNan
    ]
    if dd.face_handle == 0
        face_handle = add!(tri_renderer, tris, mat4(1.0f0),dd.face_color, false, id)
        line_handle = add!(l_renderer, lines, [dd.edge_color], [id], dd.edge_style, dd.edge_thickness)
        dd.face_handle = face_handle
        dd.edge_handle = line_handle
    else
        update_coords!(tri_renderer, dd.face_handle, tris)
        update_coords!(l_renderer, dd.edge_handle, lines)
    end

    return dd
end

function get_property_hint(::BoxDrawData, s::Symbol)
    if s== :edge_handle || s == :face_handle
        return PropertyHintNoEdit()
    end
    if s == :edge_thickness
        return PropertyHintSlider(.1, 10)
    end
    if s== :edge_style
        return PropertyHintEnum(["-", "--", ":", "~", "-.", "->", "<-"])
    end
    return PropertyHintColor()
end

function Box(callback::Function, parents::Union{Vector{NodeHandle}, Nothing};
    face_color::Union{String, UInt32, NTuple{4, Real}}=(1.0,0.0,0.0,1.0),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0.0,0.0,1.0,1.0),
    edge_thickness::Float32=Float32(1.0),
    edge_style::String = "-"
    )
    b = Box(
        Vec3FNan,
        Vec3FNan,
        Vec3FNan,
        Vec3FNan,
        Vec3FNan,
        Vec3FNan,
        Vec3FNan,
        Vec3FNan,
    )
    b.internal_corners = false
    fcol = face_color isa UInt32 ? face_color : get_color(face_color)
    ecol = edge_color isa UInt32 ? edge_color : get_color(edge_color)
    return add_node!(callback, b; parents = parents, draw_data = BoxDrawData(LineHandle(), UInt32(0), fcol, ecol, edge_thickness, get_style(edge_style)))
end    

function Box(
    ufl::Vec3F,
    ufr::Vec3F,
    ubr::Vec3F,
    ubl::Vec3F,

    dfl::Vec3F,
    dfr::Vec3F,
    dbr::Vec3F,
    dbl::Vec3F,
    internal_corners::Bool;
    face_color::Union{String, UInt32, NTuple{4, Real}}=(1.0,0.0,0.0,1.0),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0.0,0.0,1.0,1.0),
    edge_thickness::Float32=Float32(1.0),
    edge_style::String = "-"
)

    if internal_corners
        b = Box(
        ufl,
        ufr,
        ubr,
        ubl,

        dfl,
        dfr,
        dbr,
        dbl)
        b.internal_corners = true
        fcol = face_color isa UInt32 ? face_color : get_color(face_color)
        ecol = edge_color isa UInt32 ? edge_color : get_color(edge_color)
        return add_node!(b;draw_data = BoxDrawData(LineHandle(),UInt32(0), fcol, ecol, edge_thickness, get_style(edge_style)))
    end

    p =  [
        add_node!(ufl),
        add_node!(ufr),
        add_node!(ubr),
        add_node!(ubl),
        add_node!(dfl),
        add_node!(dfr),
        add_node!(dbr),
        add_node!(dbl),
    ]
    
    return Box(_box_from_corners, p; face_color=face_color, edge_color = edge_color, edge_thickness = edge_thickness, edge_style = edge_style)

end

function Box(
    ufl::NodeHandle,
    ufr::NodeHandle,
    ubr::NodeHandle,
    ubl::NodeHandle,

    dfl::NodeHandle,
    dfr::NodeHandle,
    dbr::NodeHandle,
    dbl::NodeHandle;

    face_color::Union{String, UInt32, NTuple{4, Real}}=(1.0,0.0,0.0,1.0),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0.0,0.0,1.0,1.0),
    edge_thickness::Float32=Float32(1.0),
    edge_style::String = "-"
)

    p =  [
        ufl,
        ufr,
        ubr,
        ubl,
        
        dfl,
        dfr,
        dbr,
        dbl,
    ]

    return Box(_box_from_corners, p; face_color=face_color, edge_color = edge_color, edge_thickness = edge_thickness, edge_style = edge_style) 

end

function Box(cube::NodeHandle;
    face_color::Union{String, UInt32, NTuple{4, Real}}=(1.0,0.0,0.0,1.0),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0.0,0.0,1.0,1.0),
    edge_thickness::Float32=Float32(1.0))
    edge_style::String = "-"

    return Box(_box_from_cube, [cube];face_color=face_color, edge_color = edge_color, edge_thickness = edge_thickness, edge_style = edge_style)
end

function _box_from_corners(c1, c2, c3, c4, c5, c6, c7, c8)
    b = Box(
        Vec3F(c1.x, c1.y, c1.z),
        Vec3F(c2.x, c2.y, c2.z),
        Vec3F(c3.x, c3.y, c3.z),
        Vec3F(c4.x, c4.y, c4.z),
        Vec3F(c5.x, c5.y, c5.z),
        Vec3F(c6.x, c6.y, c6.z),
        Vec3F(c7.x, c7.y, c7.z),
        Vec3F(c8.x, c8.y, c8.z)
        )
    b.internal_corners =false
    return b
end

function _box_from_cube(c)
    up = c.up
    right = c.right
    fwd = cross(right, up)
    p = c.center
    r = c.edge_length/2
    ufl = p+(-up-fwd+right)*r
    ufr = p+(-up-fwd-right)*r
    ubr = p+(-up+fwd-right)*r
    ubl = p+(-up+fwd+right)*r
    
    dfl = p+(up-fwd+right)*r
    dfr =  p+(up-fwd-right)*r
    dbr = p+(up+fwd-right)*r
    dbl = p+(up+fwd+right)*r

    b = Box(
        ufl,
        ufr,
        ubr,
        ubl,
        dfl,
        dfr,
        dbr,
        dbl
    )
    b.internal_corners = false
    return b 
end

export Box, BoxDrawData