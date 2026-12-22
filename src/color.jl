struct Color
    r::Float32
    g::Float32
    b::Float32

    function Color(r,g,b)
        return new(r,g,b)
    end

end

struct ColorAlpha
    r::Float32
    g::Float32
    b::Float32
    a::Float32
        function ColorAlpha(r,g,b,a)
        return new(r,g,b,a)
    end
end

function Color(c::Vec3T{T})::Color where T <: AbstractFloat
    return Color(c.x,c.y,c.z)
end

function Color(c::Vec3T{T})::Color where T <: Integer
    color = get_color_vec3f((c.x,c.y,c.z))
    return Color(color.x,color.y,color.z)
end

function Color(c::UInt32)::Color
    color = unpack_color(c)
    return Color(color.x,color.y,color.z)
end

function Color(c::String)::Color
    color = get_color_vec3f(c)
    return Color(color.x,color.y,color.z)
end

function ColorAlpha(c::Vec4T{T})::ColorAlpha where T<: AbstractFloat
    return ColorAlpha(c.x,c.y,c.z,c.w)
end

function ColorAlpha(c::Vec4T{T})::ColorAlpha where T <: Integer
    c = unpack_color(get_color((c.x,c.y,c.z,c.w)))
    return ColorAlpha(c.x,c.y,c.z,c.w)
end

function ColorAlpha(c::UInt32)::ColorAlpha
    c = unpack_color(c)
    return ColorAlpha(c.x,c.y,c.z,c.w)
end

function ColorAlpha(c::String)::Color
    color = unpack_color(get_color(c))
    return Color(color.x,color.y,color.z)
end

function Color(c::ColorAlpha)::Color
    return Color(c.r,c.g,c.b)
end

function ColorAlpha(c::Color)::ColorAlpha
    return ColorAlpha(c.r,c.g,c.b,1.0)
end

Base.convert(::Color, c::UInt32) = Color(c)
Base.convert(::Color, c::Vec3T{T}) where T <: Real = Color(c) 
Base.convert(::Color, c::ColorAlpha) = Color(c)

Base.convert(::ColorAlpha, c::UInt32) = ColorAlpha(c)
Base.convert(::ColorAlpha, c::Vec4T{T}) where T <: Real = ColorAlpha(c)
Base.convert(::ColorAlpha, c::Color) = ColorAlpha(c)


Base.convert(::UInt32, c::Color) = get_color((c.r,c.g,c.b))
Base.convert(::UInt32, c::ColorAlpha) = get_color((c.r,c.g,c.b,c.a))
Base.convert(::Vec3F, c::Color) = Vec3F(c.r,c.g,c.b)
Base.convert(::Vec4F, c::ColorAlpha) = Vec4F(c.r,c.g,c.b,c.a)