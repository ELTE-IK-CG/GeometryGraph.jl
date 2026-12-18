using GeometryGraph
using GLUtils

# Cubic Bezier curves drawn by the BezierRenderer: every line style, a merged chain diving through z, and the
# joins between straight cubics, plus draw_many_curves for a 25k curve stress test. Drag the points to bend the curves.

    # One cubic per line style, from four draggable control points.
    styles = [SOLID, DASHED, DOTTED, WAVE, DASH_DOT, ARROW, ARROW_REVERSED]
    for (i, style) in enumerate(styles)
        y = 3.0 * (i - 1)
        control_points = [Point(0.0, y, 0.0), Point(2.0, y + 2.0, 0.0), Point(4.0, y - 2.0, 0.0), Point(6.0, y, 0.0)]
        BezierCurve(control_points; style=style, size=4.0, color=[(1.0, 0.4, 0.0), (0.0, 0.5, 1.0)])
    end

    # A chain of six smoothly merged cubics (3k + 1 control points) diving through z. The pattern runs on
    # across the joints.
    depth = Slider(0.0, 4.0; label="depth")
    BezierCurve([depth]; style=DASH_DOT, size=3.0, color=[(1.0, 0.0, 1.0), (0.0, 1.0, 0.5)]) do depth
        anchor(k) = Vec3D(2.0 * k, -4.0 + sin(k), depth * cos(0.8 * k))
        tangent(k) = 0.5 * (anchor(k + 1) - anchor(k - 1)) / 3.0
        points = Vec3D[anchor(0)]
        for k in 0:5
            push!(points, anchor(k) + tangent(k), anchor(k + 1) - tangent(k + 1), anchor(k + 1))
        end
        return points
    end

    # Joins: a zigzag of straight cubics.
    for (i, style) in enumerate((SOLID, DASHED))
        y = 16.0 + 3.0 * (i - 1)
        BezierCurve(nothing; style=style, size=5.0, color="y") do
            corners = [Vec3D(9.0 + k, y + (isodd(k) ? 1.5 : 0.0), 0.0) for k in 0:4]
            points = Vec3D[corners[1]]
            for k in 1:4
                a, b = corners[k], corners[k + 1]
                push!(points, a + (b - a) / 3.0, a + 2.0 * (b - a) / 3.0, b)
            end
            return points
        end
    end

# Stress test: n random cubics in a box next to the examples above, with every line style mixed so both the solid
# and the patterned path get a share. The same curves can
# be drawn by the BezierRenderer (draw_many_curves) or as 32-sample ParametricCurves through the LineRenderer
# (draw_many_parametric_curves), to compare their timings.
struct RandomCubic
    control_points::Vector{Vec3D}
    colors::Vector{NTuple{3,Float64}}
    style::UInt8
    size::Float64
end

function random_cubics(n::Int; origin = Vec3D(20.0, -10.0, -10.0), extent = 40.0, curve_size = 2.0)::Vector{RandomCubic}
    styles = (SOLID, DASHED, DOTTED, WAVE, DASH_DOT, ARROW, ARROW_REVERSED)
    random_offset() = curve_size * Vec3D(2.0 * rand() - 1.0, 2.0 * rand() - 1.0, 2.0 * rand() - 1.0)
    cubics = Vector{RandomCubic}(undef, n)
    for i in 1:n
        p0 = origin + extent * Vec3D(rand(), rand(), rand())
        p1 = p0 + random_offset()
        p2 = p1 + random_offset()
        p3 = p2 + random_offset()
        cubics[i] = RandomCubic(Vec3D[p0, p1, p2, p3], [(rand(), rand(), rand()), (rand(), rand(), rand())],
                                rand(styles), 1.0 + 3.0 * rand())
    end
    return cubics
end

function draw_many_curves(cubics::Vector{RandomCubic})
    for cubic in cubics
        control_points = cubic.control_points
        BezierCurve(nothing; style=cubic.style, size=cubic.size, color=cubic.colors) do
            return control_points
        end
    end
    return nothing
end
draw_many_curves(n::Int = 25_000; kwargs...) = draw_many_curves(random_cubics(n; kwargs...))

# The same cubics as 32-sample polylines (the BezierRenderer's sample count), evaluated on the CPU in Bernstein
# form. The line renderer cycles its colors per point.
function draw_many_parametric_curves(cubics::Vector{RandomCubic}; resolution::Int = 32)
    for cubic in cubics
        (p0, p1, p2, p3) = cubic.control_points
        ParametricCurve(range(0.0, 1.0, resolution); style=cubic.style, size=cubic.size, color=cubic.colors) do t
            s = 1.0 - t
            return s^3 * p0 + 3.0 * s^2 * t * p1 + 3.0 * s * t^2 * p2 + t^3 * p3
        end
    end
    return nothing
end
draw_many_parametric_curves(n::Int = 25_000; resolution::Int = 32, kwargs...) =
    draw_many_parametric_curves(random_cubics(n; kwargs...); resolution=resolution)

# :bezier, :parametric, or :both (the same curves twice, the parametric copy shifted so they don't overlap).
const STRESS_TEST = :bezier

let cubics = random_cubics(25000)
    if STRESS_TEST == :bezier || STRESS_TEST == :both
        draw_many_curves(cubics)
    end
    if STRESS_TEST == :parametric
        draw_many_parametric_curves(cubics)
    elseif STRESS_TEST == :both
        shift = Vec3D(50.0, 0.0, 0.0)
        draw_many_parametric_curves([RandomCubic(c.control_points .+ Ref(shift), c.colors, c.style, c.size) for c in cubics])
    end
end

GeometryGraph.Wait()
