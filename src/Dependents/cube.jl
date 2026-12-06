mutable struct Cube
    center::Vec3F
    up::Vec3F
    right::Vec3F
    edge_length::Float32
    function Cube()
        return new(Vec3F(0.0), Vec3F(0,0,1), Vec3F(1,0,0), 1.0)
    end
end

edit_node_enabled(::Cube)::Bool = true

function Cube(center::Vec3T{T}, up::Vec3T{T}, right::Vec3T{T}, edge_length::Real)::NodeHandle where T <: Real
    c = _create_cube(center, up, right, edge_length)
    return add_node!(c)
end

function _create_cube(center::Vec3T{T} = Vec3F(0.0), up::Vec3T{T} = Vec3F(0,0,1), right::Vec3T{T} = Vec3F(1,0,0), edge_length::Real = 1.0)::Cube where T <: Real
    c::Cube = Cube()
    c.center = Vec3F(center.x, center.y, center.z)
    c.up = Vec3F(up.x, up.y, up.z)
    c.right = Vec3F(right.x, right.y, right.z)
    c.edge_length = Float32(edge_length)
    return c
end
export Cube