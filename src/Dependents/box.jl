mutable struct Box
    corner_1::Vec3F # top front left
    corner_2::Vec3F # top front right
    corner_3::Vec3F # top back left
    corner_4::Vec3F # top back right

    corner_5::Vec3F # bottom front left
    corner_6::Vec3F # bottom front right
    corner_7::Vec3F # bottom back left
    corner_8::Vec3F # bottom back right
    internal_corners::Bool
    function Box(
        corner_1::Vec3F,
        corner_2::Vec3F,
        corner_3::Vec3F,
        corner_4::Vec3F,

        corner_5::Vec3F,
        corner_6::Vec3F,
        corner_7::Vec3F,
        corner_8::Vec3F
    )
        new(
            corner_1,
            corner_2,
            corner_3,
            corner_4,

            corner_5,
            corner_6,
            corner_7,
            corner_8,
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
    function BoxDrawData(
        edge_handle::LineHandle = LineHandle(),
        face_handle::UInt32 = 0x00000000,
        face_color::UInt32 = get_color((255,255,255,255)),
        edge_color::UInt32 = get_color((255,255,255,255)),
        edge_thickness::Float32 = Float32(1.0),
    )
        new(
            edge_handle,
            face_handle,
            face_color,
            edge_color,
            edge_thickness
        )
    end
end

function rerender_node(dd::BoxDrawData, renderers::Dict{DataType, Renderer})
end

function render_node(b::Box, dd::BoxDrawData, renderers::Dict{DataType, Renderer})
end

function get_property_hint(::BoxDrawData, s::Symbol)
    if s== :edge_handle || s == :face_handle
        return PropertyHintNoEdit()
    end
    if s == :edge_thickness
        return PropertyHintSlider(.1, 10)
    end
    return PropertyHintColor()
end

function Box(callback::Function, parents::Union{Vector{NodeHandle}, Nothing};
    face_color::Union{String, UInt32, NTuple{4, Real}}=(255,0,0,255),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0,0,255,255),
    edge_thickness::Float32=Float32(1.0))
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
    fcol = face_color isa UInt32 ? face_color : get_color(face_color)
    ecol = edge_color isa UInt32 ? edge_color : get_color(edge_color)
    b.internal_corners = false
    return add_node!(callback, b; parents = parents, draw_data = BoxDrawData(LineHandle(), UInt32(0), fcol, ecol, edge_thickness))
end    

function Box(
    corner_1::Vec3F,
    corner_2::Vec3F,
    corner_3::Vec3F,
    corner_4::Vec3F,

    corner_5::Vec3F,
    corner_6::Vec3F,
    corner_7::Vec3F,
    corner_8::Vec3F,
    internal_corners::Bool;
    face_color::Union{String, UInt32, NTuple{4, Real}}=(255,0,0,255),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0,0,255,255),
    edge_thickness::Float32=Float32(1.0)
)

    if internal_corners
        b = Box(
        corner_1,
        corner_2,
        corner_3,
        corner_4,

        corner_5,
        corner_6,
        corner_7,
        corner_8)
        b.internal_corners = true
        fcol = face_color isa UInt32 ? face_color : get_color(face_color)
        ecol = edge_color isa UInt32 ? edge_color : get_color(edge_color)
        return add_node!(b;draw_data = BoxDrawData(LineHandle(),UInt32(0), fcol, ecol, edge_thickness))
    end

    p =  [
        add_node!(corner_1),
        add_node!(corner_2),
        add_node!(corner_3),
        add_node!(corner_4),
        add_node!(corner_5),
        add_node!(corner_6),
        add_node!(corner_7),
        add_node!(corner_8),
    ]
    
    return Box(_box_from_corners, p; face_color=face_color, edge_color = edge_color, edge_thickness = edge_thickness)

end

function Box(
    corner_1::NodeHandle,
    corner_2::NodeHandle,
    corner_3::NodeHandle,
    corner_4::NodeHandle,

    corner_5::NodeHandle,
    corner_6::NodeHandle,
    corner_7::NodeHandle,
    corner_8::NodeHandle;

    face_color::Union{String, UInt32, NTuple{4, Real}}=(255,0,0,255),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0,0,255,255),
    edge_thickness::Float32=Float32(1.0)
)

    p =  [
        corner_1,
        corner_2,
        corner_3,
        corner_4,
        corner_5,
        corner_6,
        corner_7,
        corner_8,
    ]

    return Box(_box_from_corners, p; face_color=face_color, edge_color = edge_color, edge_thickness = edge_thickness) 

end

function Box(cube::NodeHandle;
    face_color::Union{String, UInt32, NTuple{4, Real}}=(255,0,0,255),
    edge_color::Union{String, UInt32, NTuple{4, Real}}=(0,0,255,255),
    edge_thickness::Float32=Float32(1.0))

    return Box(_box_from_cube, [cube];face_color=face_color, edge_color = edge_color, edge_thickness = edge_thickness)
end

function _box_from_corners(c1, c2, c3, c4, c5, c6, c7, c8)
    b = Box(c1, c2, c3, c4, c5, c6, c7, c8)
    b.internal_corners =false
    return b
end

function _box_from_cube(c)
    up = c.up
    right = c.right
    fwd = cross(right, up)
    p = c.center
    r = c.edge_length/2
    c1 = p+(up+fwd-right)*r
    c2 = p+(up+fwd+right)*r
    c3 = p+(up-fwd-right)*r
    c4 = p+(up-fwd+right)*r
    
    c5 = p+(-up+fwd-right)*r
    c6 = p+(-up+fwd+right)*r
    c7 = p+(-up-fwd-right)*r
    c8 = p+(-up-fwd+right)*r

    b = Box(
        c1,
        c2,
        c3,
        c4,
        c5,
        c6,
        c7,
        c8
    )
    b.internal_corners = false
    return b 
end

export Box, BoxDrawData