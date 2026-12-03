mutable struct Cube
    center::Vec3F
    edge_length::Float32
    function Cube(center::Vec3T{T}, edge_length::Real) where T <: Real
        new(Vec3F(Float32(center.x),Float32(center.y),Float32(center.z)), Float32(edge_length))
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
    add_node!(c; draw_data = CubeDrawData())
    return c
end

export Cube, CubeDrawData