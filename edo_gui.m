function edo_gui
% EDO_GUI  Interfaz gráfica: Euler vs Runge-Kutta 4 para EDOs de 1er y 2do orden.
%   Ejecuta en la Command Window:   edo_gui
%   Requiere MATLAB R2018b o superior (uifigure + uigridlayout).
%   Symbolic Math Toolbox es opcional (solución exacta con dsolve).

    max_filas = 1000;   % máximo de filas que se muestran en la tabla

    % ======================= VENTANA PRINCIPAL =======================
    fig = uifigure('Name', 'Euler vs RK4 - EDOs de 1er y 2do orden', ...
                   'Position', [80 60 1250 720]);
    root = uigridlayout(fig, [1 2]);
    root.ColumnWidth = {310, '1x'};
    root.Padding = [10 10 10 10];

    % ======================= PANEL DE ENTRADA =======================
    pnl = uipanel(root, 'Title', 'Datos del problema');
    gl = uigridlayout(pnl, [11 2]);
    gl.ColumnWidth = {115, '1x'};
    gl.RowHeight = {26, 26, 26, 26, 26, 26, 26, 26, 26, 36, '1x'};

    ejemplos = { ...
        'Personalizado',                  {}; ...
        'Orden 1: y - t^2 + 1',           {'1', 'y - t^2 + 1', 0, 2, 0.5, 0, 10, ''}; ...
        'Orden 2: y''''+y = t',           {'2', 't - y', 0, 10, 0, 0, 200, ''}; ...
        'Orden 2: oscilador amortiguado', {'2', '-y - 0.5*v', 0, 10, 1, 0, 200, ''}};

    crearEtiqueta(gl, 'Ejemplo:', 1);
    ddEj = uidropdown(gl, 'Items', ejemplos(:, 1), 'ValueChangedFcn', @cargarEjemplo);
    ddEj.Layout.Row = 1; ddEj.Layout.Column = 2;

    crearEtiqueta(gl, 'Orden de la EDO:', 2);
    ddOrden = uidropdown(gl, 'Items', {'1', '2'}, 'Value', '1', ...
                         'ValueChangedFcn', @cambiarOrden);
    ddOrden.Layout.Row = 2; ddOrden.Layout.Column = 2;

    lblEDO = crearEtiqueta(gl, 'f(t,y) =', 3);
    efEDO = uieditfield(gl, 'text', 'Value', 'y - t^2 + 1');
    efEDO.Layout.Row = 3; efEDO.Layout.Column = 2;

    crearEtiqueta(gl, 't0 =', 4);
    efT0 = crearNumerico(gl, 4, 0);
    crearEtiqueta(gl, 'tf =', 5);
    efTf = crearNumerico(gl, 5, 2);
    crearEtiqueta(gl, 'y(t0) =', 6);
    efY0 = crearNumerico(gl, 6, 0.5);
    lblV0 = crearEtiqueta(gl, 'y''(t0) =', 7);
    efV0 = crearNumerico(gl, 7, 0);
    efV0.Enable = 'off';                    % solo se usa en 2do orden
    crearEtiqueta(gl, 'Pasos N =', 8);
    efN = uieditfield(gl, 'numeric', 'Value', 10, 'Limits', [1 Inf], ...
                      'RoundFractionalValues', 'on');
    efN.Layout.Row = 8; efN.Layout.Column = 2;

    crearEtiqueta(gl, 'Exacta (opc.):', 9);
    efEx = uieditfield(gl, 'text', 'Value', '', ...
                       'Tooltip', 'Solo se usa si dsolve no está disponible o falla. Ej: exp(t)*cos(t)');
    efEx.Layout.Row = 9; efEx.Layout.Column = 2;

    btn = uibutton(gl, 'push', 'Text', 'Calcular', 'FontWeight', 'bold', ...
                   'ButtonPushedFcn', @calcular);
    btn.Layout.Row = 10; btn.Layout.Column = [1 2];

    lblEst = uilabel(gl, 'WordWrap', 'on', 'VerticalAlignment', 'top', ...
        'Text', ['Usa * para multiplicar y ^ para potencias. ' ...
                 'Funciones: exp, sin, cos, log, sqrt. ' ...
                 'Variables: t, y y (2do orden) v = y''.']);
    lblEst.Layout.Row = 11; lblEst.Layout.Column = [1 2];

    % ======================= PESTAÑAS DE RESULTADOS =======================
    tabs = uitabgroup(root);

    tabG = uitab(tabs, 'Title', 'Gráficas');
    gg = uigridlayout(tabG, [2 2]);
    ax1 = uiaxes(gg); ax1.Layout.Row = 1; ax1.Layout.Column = 1;
    ax2 = uiaxes(gg); ax2.Layout.Row = 1; ax2.Layout.Column = 2;
    ax3 = uiaxes(gg); ax3.Layout.Row = 2; ax3.Layout.Column = [1 2];
    ax3.YScale = 'log';

    tabT = uitab(tabs, 'Title', 'Tabla');
    gt = uigridlayout(tabT, [1 1]);
    tbl = uitable(gt);

    tabR = uitab(tabs, 'Title', 'Resumen');
    gr = uigridlayout(tabR, [1 1]);
    ta = uitextarea(gr, 'Editable', 'off', 'FontName', 'Courier New');

    % ======================= CALLBACKS (funciones anidadas) =======================
    function cargarEjemplo(~, ~)
        idx = find(strcmp(ejemplos(:, 1), ddEj.Value), 1);
        e = ejemplos{idx, 2};
        if isempty(e), return; end
        ddOrden.Value = e{1};
        efEDO.Value = e{2};
        efT0.Value = e{3};  efTf.Value = e{4};
        efY0.Value = e{5};  efV0.Value = e{6};
        efN.Value = e{7};   efEx.Value = e{8};
        cambiarOrden();
    end

    function cambiarOrden(~, ~)
        if strcmp(ddOrden.Value, '1')
            lblEDO.Text = 'f(t,y) =';
            efV0.Enable = 'off';
        else
            lblEDO.Text = 'g(t,y,v) =';
            efV0.Enable = 'on';
        end
    end

    function calcular(~, ~)
        btn.Enable = 'off';
        lblEst.Text = 'Calculando...';
        drawnow;
        try
            orden = str2double(ddOrden.Value);
            txt = strtrim(efEDO.Value);
            if isempty(txt), error('Escribe la ecuación.'); end
            t0 = efT0.Value;  tf = efTf.Value;
            y0 = efY0.Value;  v0 = efV0.Value;
            N = round(efN.Value);
            if tf <= t0, error('tf debe ser mayor que t0.'); end
            if N < 1, error('N debe ser un entero positivo.'); end
            if orden == 1, v0 = 0; end

            res = resolver(orden, txt, t0, tf, y0, v0, N, strtrim(efEx.Value));
            mostrar(res, txt, t0, tf, y0, v0, N);
            lblEst.Text = 'Listo.';
        catch ME
            lblEst.Text = 'Ocurrió un error.';
            uialert(fig, ME.message, 'Error');
        end
        btn.Enable = 'on';
    end

    function mostrar(res, txt, t0, tf, y0, v0, N)
        orden = res.orden;
        t = res.t;
        usar_marcas = (N <= 40);
        if usar_marcas, est_eu = 'ro--'; est_rk = 'bs-';
        else,           est_eu = 'r--';  est_rk = 'b-';
        end

        % --- Gráfica de la solución ---
        cla(ax1); hold(ax1, 'on');
        plot(ax1, res.tfino, res.y_ex_f, 'k-', 'LineWidth', 2);
        plot(ax1, t, res.y_eu, est_eu, 'LineWidth', 1.3, 'MarkerSize', 5);
        plot(ax1, t, res.y_rk, est_rk, 'LineWidth', 1.3, 'MarkerSize', 5);
        hold(ax1, 'off'); grid(ax1, 'on');
        xlabel(ax1, 'Tiempo t'); ylabel(ax1, 'y(t)');
        title(ax1, sprintf('Solución (N = %d, h = %g)', N, res.h));
        legend(ax1, {res.nombre_ref, 'Euler', 'RK4'}, 'Location', 'best');

        % --- Gráfica de la derivada (solo 2do orden) ---
        cla(ax2);
        if orden == 2
            hold(ax2, 'on');
            plot(ax2, res.tfino, res.v_ex_f, 'k-', 'LineWidth', 2);
            plot(ax2, t, res.v_eu, est_eu, 'LineWidth', 1.3, 'MarkerSize', 5);
            plot(ax2, t, res.v_rk, est_rk, 'LineWidth', 1.3, 'MarkerSize', 5);
            hold(ax2, 'off'); grid(ax2, 'on');
            xlabel(ax2, 'Tiempo t'); ylabel(ax2, 'y''(t)');
            title(ax2, 'Derivada y''');
            legend(ax2, {res.nombre_ref, 'Euler', 'RK4'}, 'Location', 'best');
        else
            legend(ax2, 'off');
            title(ax2, 'Derivada y'' (solo en 2do orden)');
            xlabel(ax2, ''); ylabel(ax2, '');
        end

        % --- Gráfica de errores ---
        cla(ax3); hold(ax3, 'on');
        plot(ax3, t, max(res.err_eu, eps), 'r-o', 'LineWidth', 1.3, 'MarkerSize', 4);
        plot(ax3, t, max(res.err_rk, eps), 'b-s', 'LineWidth', 1.3, 'MarkerSize', 4);
        hold(ax3, 'off'); grid(ax3, 'on');
        xlabel(ax3, 'Tiempo t'); ylabel(ax3, 'Error absoluto');
        title(ax3, 'Errores absolutos (escala logarítmica)');
        legend(ax3, {'Error Euler', 'Error RK4'}, 'Location', 'best');

        % --- Tabla ---
        if N + 1 <= max_filas
            filas = 1:(N + 1);
            nota_tabla = '';
        else
            salto = ceil((N + 1) / max_filas);
            filas = unique([1:salto:(N + 1), N + 1]);
            nota_tabla = sprintf('(Tabla reducida: 1 de cada %d filas)', salto);
        end
        filas = filas(:);
        if orden == 1
            D = [filas - 1, t(filas)', res.y_ex(filas)', res.y_eu(filas)', ...
                 res.err_eu(filas)', res.y_rk(filas)', res.err_rk(filas)'];
            nombres = {'i', 't_i', 'Referencia', 'y_Euler', 'Error_Euler', 'y_RK4', 'Error_RK4'};
            fmt = {'%d', '%.4f', '%.6f', '%.6f', '%.3e', '%.6f', '%.3e'};
        else
            D = [filas - 1, t(filas)', res.y_ex(filas)', res.y_eu(filas)', ...
                 res.err_eu(filas)', res.y_rk(filas)', res.err_rk(filas)', ...
                 res.v_eu(filas)', res.v_rk(filas)'];
            nombres = {'i', 't_i', 'Referencia', 'y_Euler', 'Error_Euler', ...
                       'y_RK4', 'Error_RK4', 'yp_Euler', 'yp_RK4'};
            fmt = {'%d', '%.4f', '%.6f', '%.6f', '%.3e', '%.6f', '%.3e', '%.6f', '%.6f'};
        end
        C = cell(size(D));
        for k = 1:size(D, 2)
            C(:, k) = arrayfun(@(x) sprintf(fmt{k}, x), D(:, k), 'UniformOutput', false);
        end
        tbl.ColumnName = nombres;
        tbl.Data = C;

        % --- Resumen ---
        L = {};
        L{end+1} = '==================== DATOS DEL PROBLEMA ====================';
        if orden == 1
            L{end+1} = sprintf('EDO:               dy/dt = %s', txt);
            L{end+1} = sprintf('Condición inicial: y(%g) = %g', t0, y0);
        else
            L{end+1} = sprintf('EDO:               y'''' = %s   (v = y'')', txt);
            L{end+1} = sprintf('Condiciones:       y(%g) = %g,  y''(%g) = %g', t0, y0, t0, v0);
        end
        L{end+1} = sprintf('Intervalo:         [%g, %g]', t0, tf);
        L{end+1} = sprintf('Pasos N:           %d     (h = %g)', N, res.h);
        if ~isempty(res.txt_sol)
            L{end+1} = sprintf('Solución exacta:   y(t) = %s', res.txt_sol);
        else
            L{end+1} = 'Solución exacta:   no disponible (referencia: ode45)';
        end
        if ~isempty(nota_tabla), L{end+1} = nota_tabla; end
        for k = 1:numel(res.avisos), L{end+1} = ['Aviso: ' res.avisos{k}]; end
        L{end+1} = '';
        L{end+1} = '=============== RESUMEN DE ERRORES ABSOLUTOS ===============';
        L{end+1} = sprintf('%-22s | %14s | %14s', 'Método', 'Error máximo', 'Error final');
        L{end+1} = repmat('-', 1, 56);
        L{end+1} = sprintf('%-22s | %14.6e | %14.6e', 'Euler', max(res.err_eu), res.err_eu(end));
        L{end+1} = sprintf('%-22s | %14.6e | %14.6e', 'Runge-Kutta 4 (RK4)', max(res.err_rk), res.err_rk(end));
        L{end+1} = repmat('-', 1, 56);
        emax_eu = max(res.err_eu);  emax_rk = max(res.err_rk);
        if emax_rk > 0 && isfinite(emax_eu) && isfinite(emax_rk)
            L{end+1} = sprintf('RK4 es ~%.3g veces más preciso que Euler (error máximo).', emax_eu / emax_rk);
        end
        if any(~isfinite(res.y_eu)) || any(~isfinite(res.y_rk))
            L{end+1} = '* Algún método produjo Inf/NaN: la solución explota o N es muy pequeño.';
        end
        L{end+1} = '* Euler es de orden 1 y RK4 de orden 4: aumenta N para reducir el error.';
        ta.Value = L;
    end
end

% ============================================================
%  FUNCIONES LOCALES (fuera de la interfaz)
% ============================================================

function lbl = crearEtiqueta(padre, texto, fila)
    lbl = uilabel(padre, 'Text', texto, 'HorizontalAlignment', 'right');
    lbl.Layout.Row = fila; lbl.Layout.Column = 1;
end

function ef = crearNumerico(padre, fila, valor)
    ef = uieditfield(padre, 'numeric', 'Value', valor);
    ef.Layout.Row = fila; ef.Layout.Column = 2;
end

% Convierte *, / y ^ en operaciones elemento a elemento
function s = vectorizar(txt)
    s = regexprep(txt, '(?<!\.)([\*/\^])', '.$1');
end

% Evalúa una función y devuelve un vector real del mismo tamaño que tt
function x = evalua(fun, tt)
    x = double(real(fun(tt)));
    if isscalar(x) && ~isscalar(tt)
        x = x * ones(size(tt));
    end
end

% Construye g(t,y,v) a partir del texto y la valida
function g = construir_g(orden, txt)
    try
        if orden == 1
            f1 = str2func(['@(t,y) ' vectorizar(txt)]);
            p = f1(0.5, 0.5);
            g = @(t, y, v) f1(t, y);
        else
            g = str2func(['@(t,y,v) ' vectorizar(txt)]);
            p = g(0.5, 0.5, 0.5);
        end
        if ~isnumeric(p) || ~isscalar(p)
            error('La expresión no devuelve un número válido.');
        end
    catch ME
        error('Ecuación inválida: %s', ME.message);
    end
end

% Calcula Euler, RK4, solución exacta/referencia y errores
function res = resolver(orden, txt, t0, tf, y0, v0, N, txt_ex)
    g = construir_g(orden, txt);
    h = (tf - t0) / N;
    t = t0 + (0:N) * h;
    t(end) = tf;
    avisos = {};

    % Sistema de primer orden U' = F(t,U)
    if orden == 1
        F = @(tt, u) g(tt, u(1), 0);
        u0 = y0;
    else
        F = @(tt, u) [u(2); g(tt, u(1), u(2))];
        u0 = [y0; v0];
    end

    % ---- Euler ----
    y_eu = zeros(1, N + 1);  v_eu = zeros(1, N + 1);
    y_eu(1) = y0;            v_eu(1) = v0;
    for i = 1:N
        if orden == 1
            y_eu(i + 1) = y_eu(i) + h * g(t(i), y_eu(i), 0);
        else
            y_eu(i + 1) = y_eu(i) + h * v_eu(i);
            v_eu(i + 1) = v_eu(i) + h * g(t(i), y_eu(i), v_eu(i));
        end
    end

    % ---- RK4 ----
    U = zeros(orden, N + 1);
    U(:, 1) = u0;
    for i = 1:N
        k1 = F(t(i),       U(:, i));
        k2 = F(t(i) + h/2, U(:, i) + (h/2) * k1);
        k3 = F(t(i) + h/2, U(:, i) + (h/2) * k2);
        k4 = F(t(i) + h,   U(:, i) + h * k3);
        U(:, i + 1) = U(:, i) + (h/6) * (k1 + 2*k2 + 2*k3 + k4);
    end
    y_rk = U(1, :);
    if orden == 2, v_rk = U(2, :); else, v_rk = zeros(1, N + 1); end

    % ---- Solución exacta (dsolve) ----
    sol_exacta = [];  dsol_exacta = [];  txt_sol = '';
    if license('test', 'symbolic_toolbox')
        try
            syms Y(ts)
            Dy = diff(Y, ts);
            if orden == 1
                ode = (Dy == g(ts, Y(ts), 0));
                cond_ini = (Y(t0) == y0);
            else
                ode = (diff(Y, ts, 2) == g(ts, Y(ts), Dy));
                cond_ini = [Y(t0) == y0, Dy(t0) == v0];
            end
            S = dsolve(ode, cond_ini);
            if isempty(S), error('dsolve no encontró solución explícita.'); end
            if numel(S) > 1
                avisos{end+1} = sprintf('dsolve devolvió %d soluciones; se usa la primera.', numel(S));
                S = S(1);
            end
            sol_exacta = matlabFunction(S, 'Vars', ts);
            txt_sol = char(simplify(S));
            sol_exacta(t0);
            if orden == 2
                dsol_exacta = matlabFunction(diff(S, ts), 'Vars', ts);
                dsol_exacta(t0);
            end
        catch ME
            avisos{end+1} = sprintf('No se obtuvo solución simbólica (%s).', ME.message);
            sol_exacta = [];  dsol_exacta = [];  txt_sol = '';
        end
    else
        avisos{end+1} = 'Sin Symbolic Math Toolbox: no hay solución exacta automática.';
    end

    % ---- Solución exacta escrita por el usuario ----
    if isempty(sol_exacta) && ~isempty(txt_ex)
        try
            s_try = str2func(['@(t) ' vectorizar(txt_ex)]);
            evalua(s_try, t0);
            sol_exacta = s_try;
            txt_sol = txt_ex;
        catch ME
            avisos{end+1} = sprintf('Solución escrita inválida (%s).', ME.message);
        end
    end

    % ---- Referencia ----
    tfino = linspace(t0, tf, max(500, N + 1));
    y_ex = [];  y_ex_f = [];  v_ex = [];  v_ex_f = [];
    if ~isempty(sol_exacta)
        y_ex = evalua(sol_exacta, t);
        y_ex_f = evalua(sol_exacta, tfino);
        nombre_ref = 'Solución exacta';
        if orden == 2 && ~isempty(dsol_exacta)
            v_ex = evalua(dsol_exacta, t);
            v_ex_f = evalua(dsol_exacta, tfino);
        end
    else
        nombre_ref = 'Referencia (ode45)';
    end

    if isempty(y_ex) || (orden == 2 && isempty(v_ex))
        try
            opc = odeset('RelTol', 1e-10, 'AbsTol', 1e-12);
            solref = ode45(F, [t0 tf], u0, opc);
            Ut = deval(solref, t);
            Uf = deval(solref, tfino);
            if isempty(y_ex), y_ex = Ut(1, :); y_ex_f = Uf(1, :); end
            if orden == 2 && isempty(v_ex), v_ex = Ut(2, :); v_ex_f = Uf(2, :); end
        catch ME
            avisos{end+1} = sprintf('ode45 falló (%s).', ME.message);
            if isempty(y_ex), y_ex = nan(size(t)); y_ex_f = nan(size(tfino)); end
            if orden == 2 && isempty(v_ex), v_ex = nan(size(t)); v_ex_f = nan(size(tfino)); end
        end
    end

    % ---- Estructura de salida ----
    res.orden = orden;   res.h = h;       res.t = t;      res.tfino = tfino;
    res.y_eu = y_eu;     res.v_eu = v_eu; res.y_rk = y_rk; res.v_rk = v_rk;
    res.y_ex = y_ex;     res.y_ex_f = y_ex_f;
    res.v_ex = v_ex;     res.v_ex_f = v_ex_f;
    res.err_eu = abs(y_ex - y_eu);
    res.err_rk = abs(y_ex - y_rk);
    res.nombre_ref = nombre_ref;
    res.txt_sol = txt_sol;
    res.avisos = avisos;
end
