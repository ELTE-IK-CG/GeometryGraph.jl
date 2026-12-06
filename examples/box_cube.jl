using GeometryGraph
using GLUtils

# corners defined using other nodes
Box(
    Point(-3, 1, 1), # top    front left
    Point(-2, 1, 1), # top    front right
    Point(-2,-1, 1), # top    back  right
    Point(-3,-1, 1), # top    back  left
    Point(-3, 1,-1), # bottom front left
    Point(-2, 1,-1), # bottom front right
    Point(-2,-1,-1), # bottom back  right
    Point(-3,-1,-1); # bottom back  left
    face_color = (0.0,0.0,1.0,1.0),
    edge_color = "g",
    edge_thickness = Float32(3.0),
    edge_style = "--"
)

# corners are stored internally
Box(
    Vec3F(3, 1, 1),
    Vec3F(4, 1, 1),
    Vec3F(4,-1, 1),
    Vec3F(3,-1, 1),
    Vec3F(3, 1,-1),
    Vec3F(4, 1,-1),
    Vec3F(4,-1,-1),
    Vec3F(3,-1,-1),
    true;
    face_color = 0xFFFF00AA,
    edge_thickness = Float32(5.0),
    edge_style = "~"
)


# parent Vec3F nodes are created
Box(
    Vec3F(3, 1, 4),
    Vec3F(4, 1, 4),
    Vec3F(4,-1, 4),
    Vec3F(3,-1, 4),
    Vec3F(3, 1, 3),
    Vec3F(4, 1, 3),
    Vec3F(4,-1, 3),
    Vec3F(3,-1, 3),
    false;
    face_color = 0xFF00FFAA,
    edge_color = (0,255,255,255),
    edge_thickness = Float32(7.0),
    edge_style = "->"
)


# cube node defines corner positions
Box(
    Cube(
        Vec3F(0.0),   # center
        Vec3F(0,0,1), # up
        Vec3F(1,0,0), # right
        1.0           # edge length
        )
    )


GeometryGraph.Wait()