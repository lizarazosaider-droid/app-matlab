function termica_gui
% TERMICA_GUI  Dinamica termica y eficiencia electro-termica en electrodomesticos.
%   Proyecto 3er corte - Metodos Numericos (Universidad de Pamplona) - Ing. Electrica.
%
%   Ejecutar en la Command Window:   termica_gui
%   Requiere MATLAB R2019b+ (uifigure, uigridlayout, readmatrix). Sin toolboxes extra.
%
%   Archivos del proyecto (misma carpeta):
%     rk4_sistema.m      RK4 propio generico (1 EDO o sistema)      -> Tareas 1.1, 1.3
%     rk4_en_tiempos.m   RK4 evaluado en los instantes medidos
%     rk4_acoplado.m     RK4 explicito (k1..k4 de T1 y T2)           -> Tarea 2.1
%     calibrar_k.m       calibracion de k_real (min RMSE)            -> Tarea 1.3
%     calibrar_k12.m     ajuste opcional de k12 (Etapa 2)
%     etapa1_analisis.m  convergencia, eps_t, calibracion, P_dis(0)  -> Tareas 1.1-1.3
%     etapa2_simular.m   simulacion acoplada y t_eq                  -> Tarea 2.2
%     leer_datos.m / crear_plantilla.m   entrada de datos CSV/XLSX
%   Flujo: (1) cargar datos o generar plantilla SIMULADA, (2) Ejecutar Etapa 1,
%          (3) Ejecutar Etapa 2, (4) Exportar.
%   Unidades: tiempo en MINUTOS, k en 1/min, temperaturas en grados C.

    % Registra la carpeta de este archivo en el path (para encontrar rk4_*.m, leer_datos.m, etc.)
    carpeta = fileparts(mfilename('fullpath'));
    addpath(carpeta);
    faltan = {};
    for nombre = {'rk4_sistema','rk4_en_tiempos','rk4_acoplado','minimiza_1d','calibrar_k', ...
                  'calibrar_k12','leer_datos','crear_plantilla','etapa1_analisis','etapa2_simular'}
        if exist(nombre{1}, 'file') ~= 2, faltan{end+1} = [nombre{1} '.m']; end %#ok<AGROW>
    end
    if ~isempty(faltan)
        error('Faltan archivos en la carpeta %s: %s. Copie TODOS los .m del proyecto juntos.', ...
              carpeta, strjoin(faltan, ', '));
    end

    % ----------------------- Estado compartido -----------------------
    tdat = [];  Ydat = [];  simulado = false;  archivo1 = '';
    t2dat = []; Y2dat = []; sim2 = false;
    R1 = [];    R2 = [];
    r = 0;                                   % contador de filas del panel

    % ----------------------- Ventana principal -----------------------
    fig  = uifigure('Name', 'Dinamica termica - RK4 (Etapa 1 y Etapa 2)', ...
                    'Position', [40 30 1380 780]);
    root = uigridlayout(fig, [1 2]);
    root.ColumnWidth = {350, '1x'};
    root.Padding = [8 8 8 8];

    pnl = uipanel(root, 'Title', 'Parametros y datos');
    gl  = uigridlayout(pnl, [48 2]);
    gl.ColumnWidth = {170, '1x'};
    gl.RowHeight = repmat({24}, 1, 48);
    gl.RowSpacing = 4;  gl.Padding = [6 6 6 6];
    gl.Scrollable = 'on';

    % ---- Etapa 1 ----
    seccion('ETAPA 1: ENFRIAMIENTO (EDO 1er orden)');
    efEq   = campoTexto('Electrodomestico:', 'Hervidor electrico');
    efP    = campo('P nominal (W):', 1200, 'Potencia de la etiqueta del equipo');
    efV    = campo('Volumen de agua V (mL):', 250, '1 mL = 1 g  ->  m = V/1000 kg');
    efCp   = campo('cp (J/(kg C)):', 4186);
    efTamb = campo('T ambiente (C):', 18);
    efT0   = campo('T0 (C) en t = 0:', 41, '41.0 (termometro clinico) o ~75 (cocina)');
    efTf1  = campo('Horizonte Etapa 1 (min):', 12, 'Se ajusta al cargar datos');
    efKman = campo('k manual (1/min):', 0.02, 'Solo si no se usa k_real');
    cbKreal = casilla('Usar k_real en la convergencia', true);
    ddUni  = menu('Unidad de tiempo del archivo:', {'min', 's'}, 'min');
    efTcal = campo('Calentamiento: t (s) [opc.]:', 0, 'Tiempo que el equipo calento el agua. 0 = omitir');
    efTan  = campo('T agua antes de calentar (C):', 18);
    efThot = campo('T agua tras calentar (C):', 90);

    % ---- Etapa 2 ----
    seccion('ETAPA 2: SISTEMA ACOPLADO (2 EDOs)');
    efM1   = campo('m1, recipiente interno (kg):', 0.25);
    efM2   = campo('m2, recipiente externo (kg):', 1.90);
    efT20  = campo('T2(0) agua externa (C):', 20, 'Temperatura inicial del agua del recipiente externo');
    efK12  = campo('k12 (1/min):', 0.15);
    efK2a  = campo('k2a (1/min):', 0.012);
    cbK2a  = casilla('k2a = k_real (de la Etapa 1)', false);
    efTf2  = campo('Duracion Etapa 2 (min):', 15);
    efDt2  = campo('Paso RK4 Etapa 2 (min):', 0.05);
    efTol  = campo('Tolerancia |T1-T2| (C):', 1.5, 'Para t_tol (primer instante con |T1-T2| <= tol)');

    % ---- Acciones ----
    seccion('DATOS Y ACCIONES');
    boton('1. Cargar datos Etapa 1 (CSV/XLSX)', @cbCargar1);
    boton('   Generar plantilla SIMULADA y cargarla', @cbPlantilla);
    boton('   Cargar datos Etapa 2 (opcional)', @cbCargar2);
    boton('2. Ejecutar Etapa 1 (RK4 + calibracion)', @cbEjecutar1);
    boton('3. Ejecutar Etapa 2 (sistema acoplado)', @cbEjecutar2);
    boton('   Ajustar k12 con datos Etapa 2', @cbAjustar12);
    boton('4. Exportar tablas y figuras', @cbExportar);
    lblEst = uilabel(gl, 'WordWrap', 'on', 'VerticalAlignment', 'top', ...
                     'Text', 'Listo. Cargue datos o genere la plantilla simulada.');
    r = r + 1;  lblEst.Layout.Row = [r r+2];  lblEst.Layout.Column = [1 2];
    gl.RowHeight = gl.RowHeight(1:r+2);

    % ----------------------- Pestanas de resultados -----------------------
    tabs = uitabgroup(root);

    tab1 = uitab(tabs, 'Title', 'Etapa 1: convergencia');
    g1 = uigridlayout(tab1, [2 2]);
    axA = uiaxes(g1); axA.Layout.Row = 1; axA.Layout.Column = 1;
    axB = uiaxes(g1); axB.Layout.Row = 1; axB.Layout.Column = 2;
    axC = uiaxes(g1); axC.Layout.Row = 2; axC.Layout.Column = [1 2];

    tab2 = uitab(tabs, 'Title', 'Etapa 1: calibracion');
    g2 = uigridlayout(tab2, [2 2]);
    axD = uiaxes(g2); axD.Layout.Row = 1; axD.Layout.Column = 1;
    axE = uiaxes(g2); axE.Layout.Row = 1; axE.Layout.Column = 2;
    axF = uiaxes(g2); axF.Layout.Row = 2; axF.Layout.Column = [1 2];

    tab3 = uitab(tabs, 'Title', 'Etapa 2: T1(t), T2(t)');
    g3 = uigridlayout(tab3, [2 1]);
    axG = uiaxes(g3); axG.Layout.Row = 1; axG.Layout.Column = 1;
    axH = uiaxes(g3); axH.Layout.Row = 2; axH.Layout.Column = 1;

    tab4 = uitab(tabs, 'Title', 'Tablas');
    g4 = uigridlayout(tab4, [2 1]);
    tblConv = uitable(g4);  tblConv.Layout.Row = 1;
    tblDat  = uitable(g4);  tblDat.Layout.Row = 2;

    tab5 = uitab(tabs, 'Title', 'Resumen');
    g5 = uigridlayout(tab5, [1 1]);
    ta = uitextarea(g5, 'Editable', 'off', 'FontName', 'Courier New');

    % =====================================================================
    %  Constructores de controles (funciones anidadas que usan el contador r)
    % =====================================================================
    function seccion(txt)
        r = r + 1;
        l = uilabel(gl, 'Text', txt, 'FontWeight', 'bold');
        l.Layout.Row = r;  l.Layout.Column = [1 2];
    end
    function ef = campo(txt, val, tip)
        r = r + 1;
        l = uilabel(gl, 'Text', txt, 'HorizontalAlignment', 'right');
        l.Layout.Row = r;  l.Layout.Column = 1;
        ef = uieditfield(gl, 'numeric', 'Value', val);
        ef.Layout.Row = r;  ef.Layout.Column = 2;
        if nargin > 2, ef.Tooltip = tip; end
    end
    function ef = campoTexto(txt, val)
        r = r + 1;
        l = uilabel(gl, 'Text', txt, 'HorizontalAlignment', 'right');
        l.Layout.Row = r;  l.Layout.Column = 1;
        ef = uieditfield(gl, 'text', 'Value', val);
        ef.Layout.Row = r;  ef.Layout.Column = 2;
    end
    function cb = casilla(txt, val)
        r = r + 1;
        cb = uicheckbox(gl, 'Text', txt, 'Value', val);
        cb.Layout.Row = r;  cb.Layout.Column = [1 2];
    end
    function dd = menu(txt, items, val)
        r = r + 1;
        l = uilabel(gl, 'Text', txt, 'HorizontalAlignment', 'right');
        l.Layout.Row = r;  l.Layout.Column = 1;
        dd = uidropdown(gl, 'Items', items, 'Value', val);
        dd.Layout.Row = r;  dd.Layout.Column = 2;
    end
    function boton(txt, cb)
        r = r + 1;
        b = uibutton(gl, 'push', 'Text', txt, 'ButtonPushedFcn', cb, 'HorizontalAlignment', 'left');
        b.Layout.Row = r;  b.Layout.Column = [1 2];
    end

    % =====================================================================
    %  CALLBACKS
    % =====================================================================
    function cbCargar1(~, ~)
        [f, p] = uigetfile({'*.csv;*.xlsx;*.xls;*.txt', 'Datos (CSV / XLSX)'}, ...
                           'Datos experimentales - Etapa 1');
        figure(fig);
        if isequal(f, 0), return; end
        cargar1(fullfile(p, f));
    end

    function cbPlantilla(~, ~)
        [f, p] = uiputfile('plantilla_datos_SIMULADOS.csv', 'Guardar plantilla de ejemplo (SIMULADA)');
        figure(fig);
        if isequal(f, 0), return; end
        try
            crear_plantilla(fullfile(p, f));
            cargar1(fullfile(p, f));
            [~, nb] = fileparts(f);
            cargar2(fullfile(p, [nb '_etapa2.csv']));
            lblEst.Text = ['Plantilla SIMULADA creada y cargada (Etapas 1 y 2). ' ...
                           'Reemplacela por datos reales y borre la linea "SIMULADOS".'];
        catch ME
            uialert(fig, ME.message, 'Error');
        end
    end

    function cbCargar2(~, ~)
        [f, p] = uigetfile({'*.csv;*.xlsx;*.xls;*.txt', 'Datos (CSV / XLSX)'}, ...
                           'Datos Etapa 2: t, T1, T2');
        figure(fig);
        if isequal(f, 0), return; end
        cargar2(fullfile(p, f));
    end

    function cargar1(archivo)
        try
            [t, Y, sim] = leer_datos(archivo, ddUni.Value);
            if abs(t(1)) > 1e-9, t = t - t(1); end          % el modelo empieza en t = 0
            tdat = t;  Ydat = Y;  simulado = sim;  archivo1 = archivo;
            efTf1.Value = max(t);
            [~, nb, ex] = fileparts(archivo);
            msg = sprintf('Etapa 1: %s%s -> %d puntos, %d repeticion(es), t = 0..%.2f min.', ...
                          nb, ex, numel(t), size(Y, 2), max(t));
            if sim, msg = [msg ' *** DATOS SIMULADOS ***']; end
            if abs(mean(Y(1,:)) - efT0.Value) > 1.0
                msg = [msg sprintf(' Aviso: T(0) medio = %.1f C difiere de T0 = %.1f C.', mean(Y(1,:)), efT0.Value)];
            end
            lblEst.Text = msg;
        catch ME
            uialert(fig, ME.message, 'Error al leer datos');
        end
    end

    function cargar2(archivo)
        try
            [t, Y, sim] = leer_datos(archivo, ddUni.Value);
            if size(Y, 2) < 2, error('El archivo de la Etapa 2 necesita 3 columnas: t, T1, T2.'); end
            if abs(t(1)) > 1e-9, t = t - t(1); end
            t2dat = t;  Y2dat = Y(:, 1:2);  sim2 = sim;
            efTf2.Value = max(t);
        catch ME
            uialert(fig, ME.message, 'Error al leer datos Etapa 2');
        end
    end

    function par = leerPar1()
        par.Tamb = efTamb.Value;  par.T0 = efT0.Value;
        par.m  = efV.Value/1000;  par.cp = efCp.Value;  par.P = efP.Value;
        par.tf1 = efTf1.Value;    par.dts = [2 0.5 0.1];
        par.usar_kreal = cbKreal.Value;  par.k_manual = efKman.Value;
        par.hcal = 0.05;
        par.t_cal = efTcal.Value;  par.T_antes = efTan.Value;  par.T_cal = efThot.Value;
        if par.T0 <= par.Tamb, error('Se requiere T0 > T ambiente.'); end
        if par.m <= 0 || par.cp <= 0, error('V y cp deben ser positivos.'); end
        if par.tf1 <= 0, error('El horizonte debe ser positivo.'); end
    end

    function cbEjecutar1(~, ~)
        try
            lblEst.Text = 'Calculando Etapa 1...';  drawnow;
            par = leerPar1();
            R1 = etapa1_analisis(par, tdat, Ydat);   % sin datos: solo RK4 vs analitica (k manual)
            dibujar1(par);
            llenarTablas();
            escribirResumen();
            if R1.sin_datos
                lblEst.Text = sprintf(['Etapa 1 sin datos: RK4 vs analitica con k = %.5g 1/min (manual). ' ...
                                       'Cargue datos para calibrar k_real.'], R1.k_conv);
                tabs.SelectedTab = tab1;
            else
                lblEst.Text = sprintf('Etapa 1 lista: k_real = %.5f 1/min, RMSE = %.4f C.%s', ...
                                      R1.k_real, R1.rmse, ifelse(simulado, '  [DATOS SIMULADOS]', ''));
                tabs.SelectedTab = tab2;
            end
        catch ME
            uialert(fig, ME.message, 'Error en Etapa 1');
        end
    end

    function p = leerPar2()
        p.m1 = efM1.Value;  p.m2 = efM2.Value;  p.k12 = efK12.Value;
        p.Tamb = efTamb.Value;  p.T0 = efT0.Value;  p.T20 = efT20.Value;
        p.tf = efTf2.Value;  p.dt = efDt2.Value;  p.tol = efTol.Value;
        if cbK2a.Value && ~isempty(R1) && ~isnan(R1.k_real)
            efK2a.Value = R1.k_real;
        end
        p.k2a = efK2a.Value;
        if p.m1 <= 0 || p.m2 <= 0, error('m1 y m2 deben ser positivas.'); end
        if p.dt <= 0 || p.tf <= 0, error('Duracion y paso deben ser positivos.'); end
        if p.dt*max(p.k12*(1 + p.m1/p.m2), p.k2a) > 1, error('Paso demasiado grande para estos k (inestable). Reduzca el paso.'); end
    end

    function cbEjecutar2(~, ~)
        try
            lblEst.Text = 'Calculando Etapa 2...';  drawnow;
            p = leerPar2();
            R2 = etapa2_simular(p);
            dibujar2(p);
            escribirResumen();
            lblEst.Text = sprintf('Etapa 2 lista: t_eq = %.2f min, t_pico(T2) = %.2f min.', R2.t_eq, R2.t_pico);
            tabs.SelectedTab = tab3;
        catch ME
            uialert(fig, ME.message, 'Error en Etapa 2');
        end
    end

    function cbAjustar12(~, ~)
        if isempty(t2dat)
            uialert(fig, 'Cargue primero los datos de la Etapa 2 (t, T1, T2).', 'Faltan datos');
            return;
        end
        try
            p = leerPar2();
            [k12, rm] = calibrar_k12(t2dat, Y2dat(:,1), Y2dat(:,2), p, 0.05);
            efK12.Value = k12;
            lblEst.Text = sprintf('k12 ajustado = %.5f 1/min (RMSE conjunto T1,T2 = %.4f C).', k12, rm);
            cbEjecutar2();
        catch ME
            uialert(fig, ME.message, 'Error al ajustar k12');
        end
    end

    function cbExportar(~, ~)
        if isempty(R1) && isempty(R2)
            uialert(fig, 'Ejecute primero la Etapa 1 y/o la Etapa 2.', 'Nada que exportar');
            return;
        end
        d = uigetdir(pwd, 'Carpeta de destino');
        figure(fig);
        if isequal(d, 0), return; end
        try
            if ~isempty(R1)
                C = R1.conv;
                nm = {'t_min', 'T_exacta_C'};
                for i = 1:numel(C)
                    nm = [nm, {sprintf('T_RK4_dt%g_C', C(i).dt), sprintf('eps_t_dt%g_pct', C(i).dt)}]; %#ok<AGROW>
                end
                nm = strrep(nm, '.', 'p');
                writetable(array2table(R1.tabla_conv, 'VariableNames', nm), fullfile(d, 'tabla_convergencia.csv'));
                exportarEje(axA, d, 'fig_convergencia_T');   exportarEje(axB, d, 'fig_error_eps_t');
                exportarEje(axC, d, 'fig_error_vs_dt');
                if ~R1.sin_datos
                    M = [R1.tdat', R1.Tm', R1.Ts', R1.Tfit', R1.res'];
                    writetable(array2table(M, 'VariableNames', {'t_min','T_media_C','T_std_C','T_RK4_kreal_C','residuo_C'}), ...
                               fullfile(d, 'tabla_calibracion.csv'));
                    exportarEje(axD, d, 'fig_calibracion');
                    exportarEje(axE, d, 'fig_residuos');     exportarEje(axF, d, 'fig_rmse_vs_k');
                end
            end
            if ~isempty(R2)
                M = [R2.t', R2.T1', R2.T2', R2.d'];
                writetable(array2table(M, 'VariableNames', {'t_min','T1_C','T2_C','absdT_C'}), fullfile(d, 'etapa2_T1_T2.csv'));
                exportarEje(axG, d, 'fig_etapa2');  exportarEje(axH, d, 'fig_etapa2_diferencia');
            end
            fid = fopen(fullfile(d, 'resumen.txt'), 'w');
            fprintf(fid, '%s\n', ta.Value{:});
            fclose(fid);
            lblEst.Text = ['Exportado en: ' d];
        catch ME
            uialert(fig, ME.message, 'Error al exportar');
        end
    end

    % =====================================================================
    %  GRAFICAS
    % =====================================================================
    function dibujar1(par)
        sfx = ifelse(simulado, '  [DATOS SIMULADOS]', '');
        C = R1.conv;
        estilos = {'o--', 's--', '-'};
        leyendas = cell(1, numel(C));

        % --- (A) Solucion RK4 vs analitica ---
        cla(axA);  hold(axA, 'on');
        plot(axA, R1.tfino, R1.Tex_fino, 'k-', 'LineWidth', 2);
        for i = 1:numel(C)
            plot(axA, C(i).t, C(i).T, estilos{i}, 'LineWidth', 1.1, 'MarkerSize', 4);
            leyendas{i} = sprintf('RK4 \\Deltat = %g min', C(i).dt);
        end
        hold(axA, 'off');  grid(axA, 'on');
        xlabel(axA, 'Tiempo t (min)');  ylabel(axA, 'Temperatura T (°C)');
        title(axA, sprintf('RK4 vs analitica (k = %.4g 1/min)%s', R1.k_conv, sfx));
        legend(axA, [{'Analitica exacta'}, leyendas], 'Location', 'northeast');

        % --- (B) Error relativo porcentual verdadero ---
        cla(axB);  hold(axB, 'on');
        for i = 1:numel(C)
            plot(axB, C(i).t(2:end), max(C(i).eps(2:end), 1e-14), estilos{i}, 'LineWidth', 1.1, 'MarkerSize', 4);
        end
        hold(axB, 'off');  grid(axB, 'on');
        axB.YScale = 'log';
        xlabel(axB, 'Tiempo t (min)');  ylabel(axB, 'Error relativo verdadero \epsilon_t (%)');
        title(axB, 'Error \epsilon_t en cada instante');
        legend(axB, leyendas, 'Location', 'best');

        % --- (C) Error maximo vs paso (orden de convergencia) ---
        dts = [C.dt];  em = max([C.emax], 1e-14);
        cla(axC);  hold(axC, 'on');
        plot(axC, dts, em, 'bo-', 'LineWidth', 1.5, 'MarkerFaceColor', 'b');
        plot(axC, dts, em(1)*(dts/dts(1)).^4, 'k--', 'LineWidth', 1);
        hold(axC, 'off');  grid(axC, 'on');
        axC.XScale = 'log';  axC.YScale = 'log';
        xlabel(axC, 'Tamano de paso \Deltat (min)');  ylabel(axC, '\epsilon_{t,max} (%)');
        title(axC, 'Convergencia: error maximo vs \Deltat (referencia pendiente 4)');
        legend(axC, {'RK4 (calculado)', 'Pendiente 4 (O(h^4))'}, 'Location', 'southeast');

        if R1.sin_datos
            for ax = [axD axE axF]
                cla(ax);  legend(ax, 'off');
                title(ax, 'Sin datos: cargue un archivo para calibrar k_{real}');
                xlabel(ax, '');  ylabel(ax, '');
            end
            return;
        end

        % --- (D) Calibracion: datos vs RK4 ---
        [tf_, Uf] = rk4_sistema(@(t, u) -R1.k_real*(u - par.Tamb), [0 max(R1.tdat)], 0.05, par.T0);
        cla(axD);  hold(axD, 'on');
        hR = plot(axD, R1.tdat, R1.Y, '.', 'Color', [0.65 0.65 0.65], 'MarkerSize', 9);
        hE = errorbar(axD, R1.tdat, R1.Tm, R1.Ts, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 4, 'CapSize', 4);
        hF = plot(axD, tf_, Uf, 'r-', 'LineWidth', 2);
        hold(axD, 'off');  grid(axD, 'on');
        xlabel(axD, 'Tiempo t (min)');  ylabel(axD, 'Temperatura T (°C)');
        title(axD, sprintf('Ajuste: k_{real} = %.5f min^{-1}, RMSE = %.3f °C%s', R1.k_real, R1.rmse, sfx));
        legend(axD, [hE, hR(1), hF], {'Media \pm desv. estandar', 'Repeticiones', 'RK4 con k_{real}'}, 'Location', 'northeast');

        % --- (E) Residuos ---
        cla(axE);  hold(axE, 'on');
        stem(axE, R1.tdat, R1.res, 'filled', 'MarkerSize', 4);
        plot(axE, [0 max(R1.tdat)], [0 0], 'k-');
        hold(axE, 'off');  grid(axE, 'on');
        xlabel(axE, 'Tiempo t (min)');  ylabel(axE, 'T_{media} - T_{RK4} (°C)');
        title(axE, 'Residuos del ajuste');

        % --- (F) RMSE vs k ---
        cla(axF);  hold(axF, 'on');
        plot(axF, R1.curva.k, R1.curva.rmse, 'b-', 'LineWidth', 1.5);
        plot(axF, R1.k_real, R1.rmse, 'rp', 'MarkerSize', 12, 'MarkerFaceColor', 'r');
        hold(axF, 'off');  grid(axF, 'on');
        axF.XScale = 'log';  axF.YScale = 'log';
        xlabel(axF, 'k (min^{-1})');  ylabel(axF, 'RMSE (°C)');
        title(axF, 'Funcion objetivo RMSE(k): minimo = k_{real}');
        legend(axF, {'RMSE(k)', 'k_{real}'}, 'Location', 'north');
    end

    function dibujar2(p)
        sfx = ifelse(sim2 && ~isempty(t2dat), '  [datos Etapa 2 SIMULADOS]', '');
        cla(axG);  hold(axG, 'on');
        h1 = plot(axG, R2.t, R2.T1, 'r-', 'LineWidth', 2);
        h2 = plot(axG, R2.t, R2.T2, 'b-', 'LineWidth', 2);
        leyG = {'T_1 (RK4)', 'T_2 (RK4)'};  hh = [h1 h2];
        if ~isempty(t2dat)
            h3 = plot(axG, t2dat, Y2dat(:,1), 'ro', 'MarkerSize', 4);
            h4 = plot(axG, t2dat, Y2dat(:,2), 'bs', 'MarkerSize', 4);
            hh = [hh h3 h4];  leyG = [leyG, {'T_1 exp.', 'T_2 exp.'}];
        end
        yl = ylim(axG);
        h5 = plot(axG, [R2.t_eq R2.t_eq], yl, 'k--', 'LineWidth', 1.3);
        h6 = plot(axG, R2.t_pico, R2.T2max, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 13);
        hh = [hh h5 h6];
        leyG = [leyG, {sprintf('t_{eq} = %.2f min (min |T_1-T_2|)', R2.t_eq), ...
                       sprintf('T_2 max: t = %.2f min', R2.t_pico)}];
        ylim(axG, yl);
        hold(axG, 'off');  grid(axG, 'on');
        xlabel(axG, 'Tiempo t (min)');  ylabel(axG, 'Temperatura (°C)');
        title(axG, sprintf('Sistema acoplado (k_{12} = %.4g, k_{2a} = %.4g min^{-1})%s', p.k12, p.k2a, sfx));
        legend(axG, hh, leyG, 'Location', 'northeast');

        cla(axH);  hold(axH, 'on');
        plot(axH, R2.t, R2.d, 'm-', 'LineWidth', 2);
        plot(axH, [0 p.tf], [p.tol p.tol], 'k:', 'LineWidth', 1.2);
        plot(axH, R2.t_eq, R2.dmin, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 13);
        hold(axH, 'off');  grid(axH, 'on');
        xlabel(axH, 'Tiempo t (min)');  ylabel(axH, '|T_1 - T_2| (°C)');
        title(axH, 'Proximidad termica |T_1 - T_2|');
        legend(axH, {'|T_1 - T_2|', sprintf('Tolerancia %.2g °C', p.tol), 'Minimo (t_{eq})'}, 'Location', 'northeast');
    end

    % =====================================================================
    %  TABLAS Y RESUMEN
    % =====================================================================
    function llenarTablas()
        C = R1.conv;
        nm = {'t (min)', 'T exacta (°C)'};
        for i = 1:numel(C)
            nm = [nm, {sprintf('T RK4 dt=%g (°C)', C(i).dt), sprintf('eps_t dt=%g (%%)', C(i).dt)}]; %#ok<AGROW>
        end
        M = R1.tabla_conv;
        D = cell(size(M));
        for j = 1:size(M, 2)
            if j == 1, f = '%.1f'; elseif j == 2, f = '%.4f'; elseif mod(j, 2) == 1, f = '%.4f'; else, f = '%.3e'; end
            for i = 1:size(M, 1), D{i, j} = sprintf(f, M(i, j)); end
        end
        tblConv.Data = D;  tblConv.ColumnName = nm;

        if R1.sin_datos
            tblDat.Data = {};  tblDat.ColumnName = {};
            return;
        end
        nr = size(R1.Y, 2);
        nm2 = {'t (min)'};
        for j = 1:nr, nm2{end+1} = sprintf('T rep%d (°C)', j); end %#ok<AGROW>
        nm2 = [nm2, {'Media (°C)', 'Desv. est. (°C)', 'T RK4 k_real (°C)', 'Residuo (°C)'}];
        M2 = [R1.tdat', R1.Y, R1.Tm', R1.Ts', R1.Tfit', R1.res'];
        D2 = cell(size(M2));
        for j = 1:size(M2, 2)
            if j == 1, f = '%.2f'; elseif j <= nr + 1, f = '%.1f'; else, f = '%.3f'; end
            for i = 1:size(M2, 1)
                D2{i, j} = sprintf(f, M2(i, j));
            end
        end
        tblDat.Data = D2;  tblDat.ColumnName = nm2;
    end

    function escribirResumen()
        L = {};
        if ~isempty(R1)
            C = R1.conv;
            m = efV.Value/1000;
            L{end+1} = '=================== ETAPA 1: ENFRIAMIENTO (Newton) ===================';
            if simulado
                L{end+1} = '*** ATENCION: DATOS SIMULADOS. NO usar estos numeros en el informe final. ***';
            end
            L{end+1} = sprintf('Equipo: %s | P nominal = %.0f W', efEq.Value, efP.Value);
            L{end+1} = sprintf('m = %.4f kg (V = %.0f mL) | cp = %.0f J/(kg C) | Tamb = %.1f C | T0 = %.1f C', ...
                               m, efV.Value, efCp.Value, efTamb.Value, efT0.Value);
            if R1.sin_datos
                L{end+1} = 'SIN DATOS EXPERIMENTALES: solo RK4 vs solucion analitica con k manual.';
                L{end+1} = sprintf('k manual = %.5g 1/min (constante de tiempo 1/k = %.1f min)', R1.k_conv, R1.tau_min);
                L{end+1} = sprintf('P_dis(0) con k manual = %.3f W (%.3f %% de P nominal) [ESTIMADO, no calibrado]', R1.Pdis0, R1.ratio);
                L{end+1} = 'Cargue datos y vuelva a ejecutar para calibrar k_real, RMSE y P_dis(0) real.';
                L{end+1} = '';
            else
            L{end+1} = sprintf('Datos: %d instantes, %d repeticiones (archivo: %s)', numel(R1.tdat), size(R1.Y, 2), archivo1);
            L{end+1} = '';
            L{end+1} = '--- Calibracion de k_real (minimo RMSE con RK4 propio) ---';
            L{end+1} = sprintf('k_real              = %.6f 1/min = %.4e 1/s', R1.k_real, R1.k_real/60);
            L{end+1} = sprintf('Constante de tiempo = 1/k = %.1f min', R1.tau_min);
            L{end+1} = sprintf('RMSE                = %.4f C   (R^2 = %.5f)', R1.rmse, R1.R2);
            L{end+1} = sprintf('k por repeticion    = %s 1/min', mat2str(R1.k_rep, 5));
            L{end+1} = sprintf('   media +- s       = %.5f +- %.5f 1/min (%.2f %%)', R1.k_rep_mean, R1.k_rep_std, 100*R1.k_rep_std/R1.k_rep_mean);
            L{end+1} = sprintf('Desv. est. media de los datos = %.3f C (referencia: RMSE comparable => el modelo explica los datos)', mean(R1.Ts));
            L{end+1} = '';
            L{end+1} = '--- Potencia disipada inicial vs potencia nominal ---';
            L{end+1} = sprintf('P_dis(0) = m cp k_real (T0 - Tamb) = %.3f +- %.3f W', R1.Pdis0, R1.Pdis0_std);
            L{end+1} = sprintf('P nominal                          = %.0f W', R1.P_nom);
            L{end+1} = sprintf('P_dis(0) / P nominal               = %.3f %%', R1.ratio);
            if ~isnan(R1.eta)
                L{end+1} = sprintf('Eficiencia electro-termica del calentamiento = Q_util/E_el = %.0f J / %.0f J = %.1f %%', ...
                                   R1.Q_util, R1.E_el, 100*R1.eta);
                L{end+1} = sprintf('Perdidas totales durante el calentamiento ~ %.1f %% (calor al entorno, recipiente y equipo).', 100*(1 - R1.eta));
            else
                L{end+1} = '(Eficiencia electro-termica: ingrese t, T antes y T tras calentar para calcularla.)';
            end
            L{end+1} = 'Nota: P_dis(0) es la perdida al ambiente en t=0 (en reposo); no es la potencia de calentamiento.';
            L{end+1} = '';
            end
            L{end+1} = sprintf('--- Convergencia RK4 (k = %.5g 1/min%s) ---', R1.k_conv, ifelse(cbKreal.Value && ~R1.sin_datos, ' = k_real', ' manual'));
            L{end+1} = sprintf('%-12s | %6s | %14s | %14s', 'dt (min)', 'N', 'eps_t max (%)', 'eps_t rms (%)');
            L{end+1} = repmat('-', 1, 54);
            for i = 1:numel(C)
                L{end+1} = sprintf('%-12g | %6d | %14.4e | %14.4e', C(i).dt, C(i).N, C(i).emax, C(i).erms); %#ok<AGROW>
            end
            L{end+1} = sprintf('Orden observado (pendiente log-log): %s   (teorico = 4)', mat2str(R1.orden, 3));
            L{end+1} = 'Si el error ya es ~1e-12 %, el orden queda contaminado por el redondeo de maquina.';
            L{end+1} = 'Con k_real, el error de truncamiento RK4 es despreciable frente a la incertidumbre experimental.';
            L{end+1} = '';
        end
        if ~isempty(R2)
            L{end+1} = '=================== ETAPA 2: SISTEMA ACOPLADO ===================';
            L{end+1} = sprintf('m1 = %.3f kg, m2 = %.3f kg, k12 = %.5f 1/min, k2a = %.5f 1/min', efM1.Value, efM2.Value, efK12.Value, efK2a.Value);
            L{end+1} = sprintf('T1(0) = %.1f C, T2(0) = %.1f C, duracion = %.1f min, paso RK4 = %.3g min', efT0.Value, efT20.Value, efTf2.Value, efDt2.Value);
            L{end+1} = sprintf('t_eq   (min |T1-T2|)       = %.3f min  | |T1-T2|min = %.3f C | T = %.2f C%s', ...
                               R2.t_eq, R2.dmin, R2.T_eq, ifelse(R2.eq_en_borde, '  (en el borde final de la ventana)', ''));
            L{end+1} = sprintf('t_pico (T2 maxima)         = %.3f min  | T2max = %.3f C', R2.t_pico, R2.T2max);
            if isnan(R2.t_tol)
                L{end+1} = sprintf('t_tol  (|T1-T2| <= %.2g C)   = no alcanzado en la ventana', efTol.Value);
            else
                L{end+1} = sprintf('t_tol  (|T1-T2| <= %.2g C)   = %.3f min', efTol.Value, R2.t_tol);
            end
            L{end+1} = sprintf('Error RK4 estimado (Richardson h vs h/2): T1 %.2e C, T2 %.2e C', R2.err_rich(1), R2.err_rich(2));
            L{end+1} = 'Criterio: t_eq = argmin |T1(t)-T2(t)|. En este modelo T1 > T2 siempre (no se cruzan),';
            L{end+1} = 'por eso t_eq puede caer en el borde; t_pico y t_tol dan el tiempo fisico de equilibrio.';
        end
        if isempty(L), L = {'Sin resultados todavia.'}; end
        ta.Value = L;
    end
end

% =========================================================================
%  FUNCIONES LOCALES
% =========================================================================
function y = ifelse(c, a, b)
    if c, y = a; else, y = b; end
end

function exportarEje(ax, carpeta, nombre)
    try
        exportgraphics(ax, fullfile(carpeta, [nombre '.png']), 'Resolution', 300);
    catch
        % exportgraphics requiere R2020a+; si falla, se omite la figura
    end
end
