mutable struct MainWindow <: WindowDNA
    window::Window
    window_size::Vec2F
    window_pos::CImGui.ImVec2
    last_open::Bool
    tex::Texture2D
    pixel_buf::FrameBuffer
    mouse_pos::CImGui.ImVec2
    last_mouse_pos::CImGui.ImVec2
    mouse_left::Bool
    mouse_right::Bool
    mouse_middle::Bool
    last_focused::Bool
    coord_widget::ImGuiWidgetDNA
    function MainWindow(app::AppDNA, coord_widget::ImGuiWidgetDNA)
        tex = Texture2D(app._glfw.width, app._glfw.height, GL_RGB, GL_RGB, GL_FLOAT)
        fb = FrameBuffer([(GL_COLOR_ATTACHMENT0, tex)])
        self = new(Window(),Vec2F(0,0),CImGui.ImVec2(0,0), false, tex, fb, CImGui.ImVec2(0,0), CImGui.ImVec2(0,0), false, false, false, false, coord_widget)
        return self
    end
end

register_callback_for_action(f::Function, m::MainWindow, type, action) = nothing

function register_callback!(f::Function, m::MainWindow, type::UInt8, code::Cint = Cint(0), mod::UInt8 = KEY_MOD_NONE)
    push!(get!(m.event_handlers, (code, type), []), (mod, f))
end


_Window_(self::MainWindow)::Window = self.window

getWindowName(self::MainWindow) = "Subviewport"

function render(self::MainWindow, app::AppDNA)
    if (isVisible(self))
        if !self.last_open
            resize!(self.tex, Int(self.window_size.x), Int(self.window_size.y))
            self.coord_widget._anchor = Vec2F(
                (self.window_pos.x)/app._glfw.s_width,
                (self.window_pos.y+self.window_size.y)/app._glfw.s_height)
            app._opengl._subvp_open = true
            resize!(self.coord_widget, Int(app._glfw.s_width), Int(app._glfw.s_height))
            _updateScene!(app)
        end
        self.last_open =true
        
        
        isVisible_Ref = Ref(isVisible(self))

        CImGui.Begin(getWindowName(self),isVisible_Ref, CImGui.ImGuiWindowFlags_NoScrollbar | CImGui.ImGuiWindowFlags_NoBringToFrontOnFocus)

        renderContent(self, app)

        CImGui.End()

        setVisible(self,isVisible_Ref[])
    elseif self.last_open
        self.last_open = false
        app._inputs.subvp_capture = false
        app._opengl._subvp_open = false
        self.coord_widget._anchor = Vec2F(0,1)
        resize!(self.coord_widget, Int(app._glfw.s_width), Int(app._glfw.s_height))
        _updateScene!(app)
    end
end

function send_callbacks(inputs::Inputs,m::MainWindow, type::UInt8, button::Cint = Cint(0), mod::UInt8 = 0x0)
    event::Event = Event(
        type,
        mod,
        button,
        m.mouse_pos.x,
        m.mouse_pos.y,
        m.mouse_pos.x - m.last_mouse_pos.x,
        m.mouse_pos.y - m.last_mouse_pos.y,
        0,0
    )

    _input_call(inputs, event)
end

function send_callbacks(inputs::Inputs,m::MainWindow, type::UInt8, scroll_x::Cdouble, scroll_y::Cdouble)
    event::Event = Event(
        type,
        0x0,
        0,
        m.last_mouse_pos.x,
        m.last_mouse_pos.y,
        scroll_x,
        scroll_y,
        0,0
    )
    _input_call(inputs, event)
end

function renderContent(self::MainWindow, app::AppDNA)
    subvp_resize = false
    rect = CImGui.GetContentRegionAvail()
    rect = Vec2T{Float32}(min(rect.x, Float32(app._opengl._width)), min(rect.y, Float32(app._opengl._height)))
    if self.window_size != rect
        self.window_size = rect
        app._subvp_dimensions = rect
        resize!(self.tex, Int(rect.x), Int(rect.y))
        subvp_resize = true
    end

    screen_size = Vec2T{Int32}(Int32(rect.x), Int32(rect.y))
    blit_to_subvp(app._opengl, self.pixel_buf, screen_size)

    CImGui.PushStyleVar(CImGui.ImGuiStyleVar_FramePadding, (0.0,0.0))
    CImGui.ImageButton("screen",CImGui.ImTextureRef(UInt64(self.tex._id)), (rect.x, rect.y), CImGui.ImVec2(0,1), CImGui.ImVec2(1,0))
    CImGui.PopStyleVar()

    abs_mouse = CImGui.GetMousePos()
    abs_window = CImGui.GetItemRectMin()

    if abs_window != self.window_pos
        self.window_pos = abs_window
        subvp_resize = true
    end

    if subvp_resize
        self.coord_widget._anchor = Vec2F(
                (self.window_pos.x)/app._glfw.s_width,
                (self.window_pos.y+self.window_size.y)/app._glfw.s_height)
        resize!(self.coord_widget, Int(app._glfw.s_width), Int(app._glfw.s_height))
        _updateScene!(app)
        return
    end

    rel_mouse = CImGui.ImVec2(abs_mouse.x - abs_window.x, abs_mouse.y - abs_window.y)
    focused = CImGui.IsItemFocused()
    hovered = CImGui.IsItemHovered()

    app._inputs.subvp_capture = false

    if !focused && !hovered && self.last_focused
        self.mouse_left = false
        self.mouse_right = false
        self.mouse_middle = false
        self.last_focused = false
        return
    end

    if hovered && !focused && !(self.mouse_left || self.mouse_right || self.mouse_middle)
        focused = true
        CImGui.FocusItem()
    end

    self.last_focused = focused
    if (focused && hovered) || self.mouse_left || self.mouse_right || self.mouse_middle
        screen_mouse = Vec2D(rel_mouse.x + app._glfw.width - rect.x, app._glfw.height - rel_mouse.y)
        app._inputs.subvp_capture = true
        if self.mouse_pos != screen_mouse
            self.last_mouse_pos = CImGui.ImVec2(self.mouse_pos.x,self.mouse_pos.y)
            app._inputs.last_x = self.last_mouse_pos.x
            app._inputs.last_y = self.last_mouse_pos.y
            self.mouse_pos = CImGui.ImVec2(screen_mouse.x, screen_mouse.y)
            send_callbacks(app._inputs,self, MOUSE_MOVE)
        end

        if haskey(app._inputs.mouse_pressed, GLFW.MOUSE_BUTTON_LEFT)
            send_callbacks(app._inputs,self, MOUSE_BUTTON_DOWN, Cint(GLFW.MOUSE_BUTTON_LEFT), app._inputs.modifiers_held)
            self.mouse_left = true
        elseif haskey(app._inputs.mouse_released, GLFW.MOUSE_BUTTON_LEFT)
            send_callbacks(app._inputs,self, MOUSE_BUTTON_UP, Cint(GLFW.MOUSE_BUTTON_LEFT), app._inputs.modifiers_held)
            self.mouse_left = false
        end

        if haskey(app._inputs.mouse_pressed, GLFW.MOUSE_BUTTON_MIDDLE)
            send_callbacks(app._inputs,self, MOUSE_BUTTON_DOWN, Cint(GLFW.MOUSE_BUTTON_MIDDLE), app._inputs.modifiers_held)
            self.mouse_middle = true
        elseif haskey(app._inputs.mouse_released, GLFW.MOUSE_BUTTON_MIDDLE)
            send_callbacks(app._inputs,self, MOUSE_BUTTON_UP, Cint(GLFW.MOUSE_BUTTON_MIDDLE), app._inputs.modifiers_held)
            self.mouse_middle = false
        end

        if haskey(app._inputs.mouse_pressed, GLFW.MOUSE_BUTTON_RIGHT)
            send_callbacks(app._inputs,self, MOUSE_BUTTON_DOWN, Cint(GLFW.MOUSE_BUTTON_RIGHT), app._inputs.modifiers_held)
            self.mouse_right = true
        elseif haskey(app._inputs.mouse_released, GLFW.MOUSE_BUTTON_RIGHT)
            send_callbacks(app._inputs,self, MOUSE_BUTTON_UP, Cint(GLFW.MOUSE_BUTTON_RIGHT), app._inputs.modifiers_held)
            self.mouse_right = false
        end

        if app._inputs.last_scroll != Vec2D(0,0)
            send_callbacks(app._inputs,self, MOUSE_WHEEL, Cdouble(app._inputs.last_scroll.x), Cdouble(app._inputs.last_scroll.y))
        end

        for k in values(app._inputs.keys_pressed)
            _input_call(app._inputs, k)
        end

        for k in values(app._inputs.keys_released)
            _input_call(app._inputs, k)
        end

    end
end