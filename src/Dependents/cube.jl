mutable struct Cube
    center::Vec3F
    up::Vec3F
    right::Vec3F
    edge_length::Float32
    function Cube(center::Vec3T{T}, up::Vec3T{T}, edge_length::Real) where T <: Real
        new(
            Vec3F(Float32(center.x),Float32(center.y),Float32(center.z)),
            Vec3F(Float32(up.x),Float32(up.y),Float32(up.z)),
            Vec3F(Float32(right.x),Float32(right.y),Float32(right.z)),
            Float32(edge_length))
    end
end

edit_node_enabled(::Cube)::Bool = true

struct CubeDrawData
end

function get_property_hint(dd::CubeDrawData, property::Symbol)::PropertyHint
    return PropertyHintNoEdit()
end

function recostruct_node(dd::CubeDrawData, properties::Dict{Symbol, Any})::CubeDrawData
    return dd
end

function rerender_node(dd::CubeDrawData, renderers::Dict{DataType, Renderer})
end

function render_node(cube::Cube, dd::CubeDrawData, renderers::Dict{DataType,Renderer}, id::UInt32)::CubeDrawData
    return dd
end

function Cube()
    c = Cube(Vec3F(0.0), 1.0)
    Box(_box_from_cube, [c])
    return add_node!(c; draw_data = CubeDrawData())
end

function _box_from_cube(c)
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
    return 
end

export Cube, CubeDrawData