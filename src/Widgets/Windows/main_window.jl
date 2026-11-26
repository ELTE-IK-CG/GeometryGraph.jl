mutable struct MainWindow <: WindowDNA
    window::Window
    window_rect::Vec2F
    last_open::Bool
    tex::Union{Nothing, Texture2D}
    mouse_pos::CImGui.ImVec2
    mouse_left::Bool
    mouse_right::Bool
    function MainWindow()
        new(Window(),Vec2F(0,0), false, nothing, CImGui.ImVec2(0,0), false, false)
    end
end

_Window_(self::MainWindow)::Window = self.window

getWindowName(self::MainWindow) = "Main View"

function render(self::MainWindow, app::AppDNA)
    if (isVisible(self))
        if !self.last_open
            self.tex = Texture2D(self.window_rect.x, self.window_rect.y, GL_RGB, GL_RGB, GL_FLOAT)
        end
        self.last_open =true
        
        isVisible_Ref = Ref(isVisible(self))

        CImGui.Begin(getWindowName(self),isVisible_Ref)

        renderContent(self, app)

        CImGui.End()
        
        setVisible(self,isVisible_Ref[])
    elseif self.last_open
        self.last_open = false
        destroy!(self.tex)
        self.tex = nothing
    end
end


function renderContent(self::MainWindow, app::AppDNA)

    rect = CImGui.GetContentRegionAvail()
    rect = Vec2T{Float32}(min(rect.x, Float32(app._opengl._width)), min(rect.y, Float32(app._opengl._height)))
    if self.window_rect != rect
        self.window_rect = rect
        resize!(self.tex, Int(rect.x), Int(rect.y))
    end

    screen_size = Vec2T{Int32}(Int32(rect.x), Int32(rect.y))
    image = screen_capture(app._opengl, app._cam, app._hovered, true, screen_size)
    upload!(self.tex, image[1])

    CImGui.PushStyleVar(CImGui.ImGuiStyleVar_FramePadding, (0.0,0.0))
    clicked::Bool = CImGui.ImageButton("screen",CImGui.ImTextureRef(UInt64(self.tex._id)), (rect.x, rect.y), CImGui.ImVec2(0,1), CImGui.ImVec2(1,0))

    abs_mouse = CImGui.GetMousePos()
    abs_window = CImGui.GetItemRectMin()
    rel_mouse = CImGui.ImVec2(abs_mouse.x - abs_window.x, abs_mouse.y - abs_window.y)
    hovered = CImGui.IsItemHovered()
    focused = CImGui.IsItemFocused()
    
    if focused && (hovered || self.mouse_left || self.mouse_right)
        if self.mouse_pos != rel_mouse
            println("mouse moved: $rel_mouse")
            screen_mouse = Vec2D(rel_mouse.x + app._opengl._width - rect.x, rel_mouse.y)
            _mouse_move_callback(app._glfw, app._glfw._window, screen_mouse.x, screen_mouse.y, app._inputs, true)
            self.mouse_pos = rel_mouse
        end
        if CImGui.IsMouseDown(CImGui.ImGuiMouseButton_Left) && !self.mouse_left
            println("mouse left down")
            _mouse_button_callback(app._glfw._window, GLFW.MOUSE_BUTTON_LEFT, GLFW.PRESS, Cint(app._inputs.modifiers_held),  app._inputs, true)
            self.mouse_left = true
        elseif self.mouse_left
            println("mouse left up")
            _mouse_button_callback(app._glfw._window, GLFW.MOUSE_BUTTON_LEFT, GLFW.RELEASE, Cint(app._inputs.modifiers_held),  app._inputs, true)
            self.mouse_left = false
        end
        if CImGui.IsMouseDown(CImGui.ImGuiMouseButton_Right) && !self.mouse_right
            println("mouse right down")
            _mouse_button_callback(app._glfw._window, GLFW.MOUSE_BUTTON_RIGHT, GLFW.PRESS, Cint(app._inputs.modifiers_held),  app._inputs, true)
            self.mouse_right = true
        elseif self.mouse_right
            println("mouse right up")
            _mouse_button_callback(app._glfw._window, GLFW.MOUSE_BUTTON_RIGHT, GLFW.RELEASE, Cint(app._inputs.modifiers_held),  app._inputs)
            self.mouse_right = false
        end
    end
    CImGui.PopStyleVar()
end