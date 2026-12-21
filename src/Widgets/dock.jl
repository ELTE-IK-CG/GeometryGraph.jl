
mutable struct Dock <: ImGuiDNA
    _windows::Vector{WindowDNA}
    _options_window::WindowDNA
    _scratch_path::String
    _toml_file::String
    _init::Bool
    function Dock()
        windows = Vector{WindowDNA}()
        new(windows, OptionsWindow(), "dock_state", "dock_state.toml", false)
    end
end

function render(self::Dock, app::AppDNA)

    id = CImGui.GetID("Main Dock")
    
    if !self._init && !isfile(@get_scratch!(self._scratch_path)*"/"*self._toml_file)
        default_layout(self, id)
    end
    CImGui.DockSpaceOverViewport(id, CImGui.GetMainViewport(), CImGui.ImGuiDockNodeFlags_PassthruCentralNode)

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
                if getWindowName(w) == "Subviewport"
                    continue
                end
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
    if !self._init
        load_dock_state(self)
        self._init = true
    end
    for window in self._windows
        render(window, app)
    end
    render(self._options_window, app)
end

function save_dock_state(self::Dock)
    path = @get_scratch!(self._scratch_path)*"/"*self._toml_file
    path = touch(path)
    file = open(path, "w")
    dict = Dict(
        "open" => Dict()
    )
    for w in self._windows
        dict["open"][getWindowName(w)] = isVisible(w)
    end
    TOML.print(file, dict)
    close(file)
end

function load_dock_state(self::Dock)
    path = @get_scratch!(self._scratch_path)*"/"*self._toml_file
    if isfile(path)
        names = Dict{String,WindowDNA}()
        for w in self._windows
            names[getWindowName(w)] = w
        end
        d = TOML.parsefile(path)
        if haskey(d, "open") && d["open"] isa Dict
            for k in keys(d["open"])
                o = d["open"][k]
                if haskey(names, k)
                    if o && !isVisible(names[k])
                        toggle!(names[k])
                    elseif !o && isVisible(names[k])
                        toggle!(names[k])
                    end
                end
            end
        end
        
    else
        save_dock_state(self)
    end
end

function default_layout(self::Dock, id)
    vp = CImGui.GetMainViewport()
    
    CImGui.DockBuilderRemoveNode(id)
    CImGui.DockBuilderAddNode(id, Int64(CImGui.ImGuiDockNodeFlags_DockSpace))
    CImGui.DockBuilderSetNodeSize(id, unsafe_load(vp.Size))

    right::CImGui.ImGuiID = CImGui.DockBuilderSplitNode(id, CImGui.ImGuiDir_Right, 0.2, C_NULL, C_NULL)
    subvp::CImGui.ImGuiID = right - 1 # LEFT of right
    
    elem::CImGui.ImGuiID = CImGui.DockBuilderSplitNode(right, CImGui.ImGuiDir_Up, 0.5, C_NULL, C_NULL)
    insp::CImGui.ImGuiID = elem + 1 # BELOW elem

    CImGui.DockBuilderDockWindow("Subviewport", subvp)
    CImGui.DockBuilderDockWindow("Scene Elements", elem)
    CImGui.DockBuilderDockWindow("Inspector", insp)
    CImGui.DockBuilderFinish(id)
    
    for w in self._windows
        if (getWindowName(w) in ("Subviewport", "Node Properties"))
            if !isVisible(w)
                toggle!(w)
            end
        elseif isVisible(w)
            toggle!(w)
        end
    end
    save_dock_state(self)
end

function add!(self::Dock,window::WindowDNA)
    push!(self._windows,window)
end
