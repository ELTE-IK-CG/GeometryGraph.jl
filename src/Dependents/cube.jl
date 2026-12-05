mutable struct Cube
    center::Vec3F
    up::Vec3F
    right::Vec3F
    edge_length::Float32
    function Cube(center::Vec3T{T}, up::Vec3T{T}, right::Vec3T{T}, edge_length::Real) where T <: Real
        new(
            Vec3F(Float32(center.x),Float32(center.y),Float32(center.z)),
            Vec3F(Float32(up.x),Float32(up.y),Float32(up.z)),
            Vec3F(Float32(right.x),Float32(right.y),Float32(right.z)),
            Float32(edge_length))
    end
end

edit_node_enabled(::Cube)::Bool = true

function Cube()
    c = Cube(Vec3F(0.0), Vec3F(0,0,1), Vec3F(1,0,0), 1.0)
    return add_node!(c)
end

export Cube