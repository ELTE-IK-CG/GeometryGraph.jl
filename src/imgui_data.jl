
# ? ---------------------------------
# ! ImGuiData
# ? ---------------------------------

const _FONT_FOLDER::String = joinpath(pkgdir(@__MODULE__),"src","Fonts")
const ImPlotColormap_GeometryGraph::String = "GeometryGraph"

mutable struct ImGuiData <: ImGuiDNA
    _textFont::Ptr{CImGui.lib.ImFont}
    _iconFont::Ptr{CImGui.lib.ImFont}

    _widgets::Vector{ImGuiWidgetDNA}
    _dock::Dock

    _coordinatesWidget::CoordinatesWidget

    # GREEN Thread
    function ImGuiData(app::AppDNA)
        glfwD::GLFWData = getGLFW(app)
        openglD::OpenGLData = getOpenGL(app)
        graph::GeometryPlotGraph = app.graph

        imgui_context = CImGui.CreateContext()

        CImGui.StyleColorsDark()
        io = CImGui.GetIO()
        io.ConfigDpiScaleFonts = true
        io.ConfigFlags = unsafe_load(io.ConfigFlags) | Int32(CImGui.ImGuiConfigFlags_DockingEnable)
        
        CImGui.ImGui_ImplGlfw_InitForOpenGL(glfwD._window.handle, true)
        CImGui.ImGui_ImplOpenGL3_Init("#version 330")
        ImPlot.SetCurrentContext(ImPlot.CreateContext())
        add_colormap()

        textFont = CImGui.AddFontFromFileTTF(unsafe_load(io.Fonts),joinpath(_FONT_FOLDER,"Roboto.ttf"),16)
        iconFont = CImGui.AddFontFromFileTTF(unsafe_load(io.Fonts),joinpath(_FONT_FOLDER,"MaterialSymbolsRounded.ttf"),24)

        widgets = Vector{ImGuiWidgetDNA}()
        dock = Dock()

        coordinatesWidget = CoordinatesWidget(app._opengl._renderers[GizmoRenderer]::GizmoRenderer)
        push!(widgets,coordinatesWidget)

        add!(dock,GuiDependentsWindow(graph))
        add!(dock,Console())
        add!(dock,PerformanceWindow())
        add!(dock,PropertyWindow(graph,openglD._renderers))
        add!(dock,FrameTime())
        add!(dock, MainWindow(app, coordinatesWidget))
        dock._options_window = OptionsWindow()

        

        self = new(textFont,iconFont,#=pool,dependents,=#widgets,dock,coordinatesWidget)
        on_setting_changed((v) -> CImGui.GetStyle().FontScaleMain = v, "Graphics/Display/UI Scale")
        resize!(self,glfwD)
        return self
    end
end

function render!(self::ImGuiData,app::AppDNA)

    CImGui.ImGui_ImplOpenGL3_NewFrame()
    CImGui.ImGui_ImplGlfw_NewFrame()
    CImGui.NewFrame()
    CImGui.DockSpaceOverViewport(0, CImGui.GetMainViewport(), CImGui.ImGuiDockNodeFlags_PassthruCentralNode)
    scale = unsafe_load(CImGui.GetStyle().FontScaleMain) * unsafe_load(CImGui.GetStyle().FontScaleDpi)
    render(self._dock, app)
    for widget in self._widgets
        render(widget,app, scale)
    end

    CImGui.Render()
    CImGui.ImGui_ImplOpenGL3_RenderDrawData(CImGui.GetDrawData())
end

function renderBuildingState(::Any, ::AppDNA)
    return nothing
end

function renderBuildingState(self::ImGuiData,app::AppDNA)
    CImGui.ImGui_ImplOpenGL3_NewFrame()
    CImGui.ImGui_ImplGlfw_NewFrame()
    CImGui.NewFrame()

    for widget in self._widgets
        renderBuildingState(widget,app)
    end

    CImGui.Render()
    CImGui.ImGui_ImplOpenGL3_RenderDrawData(CImGui.GetDrawData())
end

function resize!(self::ImGuiData,window::GLFWData)
    for widget in self._widgets
        resize!(widget,Int(window.s_width),Int(window.s_height))
    end
end

function destroy!(self::ImGuiData)::Nothing
    ImPlot.DestroyContext(ImPlot.GetCurrentContext())
    CImGui.ImGui_ImplOpenGL3_Shutdown()
    CImGui.ImGui_ImplGlfw_Shutdown()
    CImGui.DestroyContext()
    save_dock_state(self._dock)
    return nothing
end

function add_colormap()
    geometry_graph_colors = [ImPlot.GetColormapColor(i,ImPlot.ImPlotColormap_Dark) for i in 0:ImPlot.GetColormapSize(ImPlot.ImPlotColormap_Dark)-1]
    geometry_graph_colors[2], geometry_graph_colors[3] = geometry_graph_colors[3], geometry_graph_colors[2]
    ImPlot.AddColormap(ImPlotColormap_GeometryGraph,geometry_graph_colors,length(geometry_graph_colors))
end
