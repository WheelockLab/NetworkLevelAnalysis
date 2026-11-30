function checkHeadMotion(fig, input_struct, motion, remove_index)
    
    network_atlas = input_struct.net_atlas;
    functional_connectivity = input_struct.func_conn;
    if (any(isnan(functional_connectivity.v(:)))) || (any(find(functional_connectivity.v == 0)))
        msgbox("Functional Connectivity contains zeros or NaNs. Please correct this and try again")
        return
    end
    if remove_index ~= 0
        [new_netatlas, functional_connectivity] = nla.removeNetworks(input_struct.net_atlas, input_struct.net_atlas.nets(remove_index).name, strcat(input_struct.net_atlas.name, '_-', input_struct.net_atlas.nets(remove_index).name), input_struct.func_conn);
        network_atlas = nla.NetworkAtlas(new_netatlas);
        if ~isa(functional_connectivity, 'nla.TriMatrix')
            functional_connectivity = nla.TriMatrix(functional_connectivity);
        end        
    end

    prog = uiprogressdlg(fig, 'Title', 'Generating figures', 'Message', 'Generating head motion figures');
    prog.Value = 0.02;
    distances = nla.helpers.euclidianDistanceROIs(network_atlas);
    prog.Value = 0.75;
    [r_vec, p_vec] = corr(motion, functional_connectivity.v', 'type', 'Pearson');
    if any(isnan(r_vec))
        msgbox("Please choose another column for motion variable. NaN's are present or value is constant")
        return
    end
    
    prob = nla.TriMatrix(network_atlas.numROIs());
    r = nla.TriMatrix(network_atlas.numROIs());
    h = nla.TriMatrix(network_atlas.numROIs(), 'logical');
    prob.v = p_vec';
    r.v = r_vec';
    h.v = nla.lib.fdr_bh(prob.v);
    
    prog.Value = 0.98;
    
    %% Visualization of head motion on brain
    color_scale = 1000;
    color_map = turbo(color_scale);
    mesh_alpha = 0.5;
    ROI_radius = 4;
    ctx = nla.gfx.MeshType.STD;
    llimit = -0.3;
    ulimit = 0.3;
    
    fig = nla.gfx.createFigure(1800, 900);
    matrix_plot = nla.gfx.plots.MatrixPlot(fig, "FC-motion correlation (Pearson's r)", r, network_atlas.nets,...
        nla.gfx.FigSize.LARGE, 'lower_limit', llimit, 'upper_limit', ulimit);
    matrix_plot.displayImage();
    width = matrix_plot.image_dimensions("image_width");
    height = matrix_plot.image_dimensions("image_height");
    fig.Position(3) = width * 2;
    fig.Position(4) = height;

    ax = subplot('Position', [0.780, 0.540, 0.20, 0.40]);
    nla.gfx.setTitle(ax, sprintf("FC-motion correlation (Pearson's r) (q < 0.05)\n"));
    nla.gfx.drawROIsOnCortex(ax, network_atlas, ctx, mesh_alpha, ROI_radius, nla.gfx.ViewPos.DORSAL, false,...
        nla.gfx.BrainColorMode.NONE);
    
    for col = 1:network_atlas.numROIs()
        for row = (col + 1):network_atlas.numROIs()
            pos1 = network_atlas.ROIs(row).pos;
            pos2 = network_atlas.ROIs(col).pos;
            
            edge_color = nla.gfx.valToColor(r.get(row, col), llimit, ulimit, color_map);
            
            p = plot3([pos1(1), pos2(1)], [pos1(2), pos2(2)], [pos1(3), pos2(3)], 'Color', edge_color, 'LineWidth', 2);
            p.Annotation.LegendInformation.IconDisplayStyle = 'off';
        end
    end
    
    light('Position',[0,100,100],'Style','local');
    
    num_ticks = 10;
    colormap(ax, color_map);
    cb = colorbar(ax);

    ticks = [0:num_ticks];
    cb.Ticks = double(ticks) ./ num_ticks;

    % tick labels
    labels = {};
    for i = ticks
        labels{i + 1} = sprintf("%.2g", llimit + (i * ((double(ulimit - llimit) / num_ticks))));
    end
    cb.TickLabels = labels;
    caxis(ax, [0, 1]);
    
    %% Distribution of corr
    ax = subplot('Position', [0.525, 0.075, 0.1875, 0.425]);
    nla.gfx.setTitle(ax, "FC-Motion Correlation Histogram");
    histogram(ax, r_vec, 'EdgeColor', 'black', 'FaceColor', 'black');
    xlabel(ax, 'FC-Motion Correlation (Pearson r)');
    
    %% Heatmap of corr/distance
    ax = subplot('Position', [0.755, 0.075, 0.225, 0.425]);
    nla.gfx.setTitle(ax, "FC-Motion Correlation vs. ROI Distance");
    [values, centers] = hist3([distances.v, r_vec'], [50, 50]);
    imagesc(ax, centers{:}, values');
    xlabel(ax, 'Euclidian Distance');
    ylabel(ax, 'FC-Motion Correlation (Pearson r)');
    colorbar(ax);
    axis(ax, 'xy');
    
    % Least-squares regression line
    lsline_coeff = polyfit(distances.v, r_vec', 1);
    lsline_x = linspace(ax.XLim(1), ax.XLim(2), 2);
    lsline_y = polyval(lsline_coeff, lsline_x);
    hold('on');
    plot(lsline_x, lsline_y, 'r');
    
    %% Summary statistics
    percent_sig = (sum(h.v) ./ numel(h.v)) * 100;
    med_abs_corr = median(abs(r.v));
    fc_motion_distance_corr = corr(r.v, distances.v);
    
    ax = subplot('Position', [0.525, 0.95, 0.1875, 0.40]);
    nla.gfx.hideAxes(ax);
    text(ax, 0, 0, sprintf("Percent of significant edges: %0.2f%%\nMedian absolute correlation: %0.2f\nFC-motion-distance correlation: %0.2f",...
        percent_sig, med_abs_corr, fc_motion_distance_corr), 'HorizontalAlignment', 'left', 'VerticalAlignment', 'top');
    
    close(prog);
end

