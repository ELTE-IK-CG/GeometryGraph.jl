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
    edge_handles::Vector{LineHandle}
    face_handles::Matrix{UInt32}
    face_1_color::UInt32
    face_2_color::UInt32
    face_3_color::UInt32
    face_4_color::UInt32
    face_5_color::UInt32
    face_6_color::UInt32
    edge_color::UInt32
    edge_thickness::Float32
    function BoxDrawData(
        face_1_color::UInt32 = get_color(1,1,1),
        face_2_color::UInt32 = get_color(1,1,1),
        face_3_color::UInt32 = get_color(1,1,1),
        face_4_color::UInt32 = get_color(1,1,1),
        face_5_color::UInt32 = get_color(1,1,1),
        face_6_color::UInt32 = get_color(1,1,1),
        edge_color::UInt32 = get_color(1,1,1),
        edge_thickness::Float32 = 1,
    )
        new(
            [],
            Matrix(0x0, 2,6),
            face_1_color,
            face_2_color,
            face_3_color,
            face_4_color,
            face_5_color,
            face_6_color,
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
    if s== :edge_handles || s == :triangle_handles
        return PropertyHintNoEdit
    end
    if s == :edge_thickness
        return PropertyHintSlider(.1, 10)
    end
    return PropertyHintColor()
end

function Box(callback::Function, parents::Union{Vector{NodeHandle}, Nothing})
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
    return add_node!(callback, b; parents = parents)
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
    internal_corners::Bool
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
        return add_node!(b)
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
    
    return Box(_box_from_corners, p)

end

function Box(
    corner_1::NodeHandle,
    corner_2::NodeHandle,
    corner_3::NodeHandle,
    corner_4::NodeHandle,

    corner_5::NodeHandle,
    corner_6::NodeHandle,
    corner_7::NodeHandle,
    corner_8::NodeHandle,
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

    return Box(_box_from_corners, p) 

end

function Box(cube::NodeHandle)
    return Box(_box_from_cube, [cube])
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