
mutable struct Dock <: ImGuiDNA
    
    _windows::Vector{WindowDNA}
    _options_window::WindowDNA
    function Dock()

        windows = Vector{WindowDNA}()

        new(windows)
    end
end



function render(self::Dock, app::AppDNA)

    if CImGui.BeginMainMenuBar()
        if CImGui.BeginMenu("Options")
            if CImGui.MenuItem("Preferences")
                toggle!(self._options_window)
            end
            CImGui.EndMenu()
        end
        if CImGui.BeginMenu("Scene")
            if CImGui.MenuItem("Reset Scene")
                app._need_clear = true
            end
            CImGui.EndMenu()
        end

        if CImGui.BeginMenu("Windows")
            swap = -1
            for i in sortperm(self._windows)
                w = self._windows[i]
                if CImGui.MenuItem(getWindowName(w), C_NULL, isVisible(w))
                    toggle!(w)
                    if isVisible(w)
                        swap = i
                    end
                end
            end
            if swap > -1
                w = self._windows[end]
                self._windows[end] = self._windows[swap]
                self._windows[swap] = w
            end 
            CImGui.EndMenu()
        end

        CImGui.EndMainMenuBar()
    end

    for window in self._windows
        render(window, app)
    end
    render(self._options_window, app)
end



function add!(self::Dock,window::WindowDNA)
    push!(self._windows,window)
end

# function resize!(self::Dock,windowWidth::Int,windowHeight::Int)
#     width,height,posX,posY,collapsedPosX,collapsedPosY = _northAnchoredDockDimensions(windowWidth,windowHeight)
#     
#     self._width = width
#     self._height = height
#     self._posX = posX
#     self._posY = posY
#     self._collapsedPosX = collapsedPosX
#     self._collapsedPosY = collapsedPosY
# end