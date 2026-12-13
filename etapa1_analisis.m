function R = etapa1_analisis(par, tdat, Ydat)
% ETAPA1_ANALISIS  Tareas 1.1, 1.2 y 1.3 (Etapa 1: enfriamiento de Newton).
%
%   par.Tamb, par.T0 [C]; par.m [kg]; par.cp [J/(kg C)]; par.P [W] (nominal)
%   par.tf1 [min] horizonte de la convergencia; par.dts = [2 0.5 0.1] [min]
%   par.usar_kreal (bool), par.k_manual [1/min]  -> k usado en la convergencia
%   par.hcal [min] paso interno de la calibracion;  par.t_cal [s], par.T_antes, par.T_cal [C]
%   tdat [min] (n x 1), Ydat [C] (n x r repeticiones)
%
%   Unidades: tiempo en MINUTOS, k en 1/min. P_dis(0) se calcula con k en 1/s.
    if nargin < 3, tdat = [];  Ydat = []; end
    R.sin_datos = isempty(tdat);
    tdat = tdat(:)';
    R.tdat = tdat;  R.Y = Ydat;
    R.Tm = [];  R.Ts = [];  R.Tfit = [];  R.res = [];  R.curva = [];
    R.k_real = NaN;  R.rmse = NaN;  R.R2 = NaN;
    R.k_rep = NaN;  R.rmse_rep = NaN;  R.k_rep_mean = NaN;  R.k_rep_std = NaN;

    if ~R.sin_datos
        [Tm, Ts] = estadistica_filas(Ydat);   % promedio y desv. estandar muestral (ignora NaN)
        R.Tm = Tm';  R.Ts = Ts';

        % ---- Tarea 1.3: calibracion de k_real (minimiza RMSE con RK4 propio) ----
        [k, rmse, Tfit, curva] = calibrar_k(tdat, R.Tm, par.Tamb, par.T0, par.hcal);
        R.k_real = k;  R.rmse = rmse;  R.Tfit = Tfit;  R.curva = curva;
        R.res = R.Tm - Tfit;
        ss_res = sum(R.res.^2);  ss_tot = sum((R.Tm - mean(R.Tm)).^2);
        R.R2 = 1 - ss_res/max(ss_tot, eps);

        % k de cada repeticion (dispersion experimental)
        nr = size(Ydat, 2);
        R.k_rep = zeros(1, nr);  R.rmse_rep = zeros(1, nr);
        for j = 1:nr
            [R.k_rep(j), R.rmse_rep(j)] = calibrar_k(tdat, Ydat(:,j)', par.Tamb, par.T0, par.hcal);
        end
        R.k_rep_mean = mean(R.k_rep);
        R.k_rep_std  = std(R.k_rep);
    end

    % k usado en la convergencia: k_real si hay datos y se pide; si no, k manual
    kc = par.k_manual;
    if par.usar_kreal && ~R.sin_datos, kc = R.k_real; end
    R.k_conv = kc;

    % ---- Potencia disipada inicial y comparacion con P nominal ----
    ks = kc/60;                                             % 1/s
    R.Pdis0     = par.m*par.cp*ks*(par.T0 - par.Tamb);      % W
    R.Pdis0_std = par.m*par.cp*(R.k_rep_std/60)*(par.T0 - par.Tamb);
    R.P_nom     = par.P;
    R.ratio     = 100*R.Pdis0/par.P;                        % % de la potencia nominal
    R.eta = NaN;  R.Q_util = NaN;  R.E_el = NaN;
    if par.t_cal > 0 && par.P > 0
        R.Q_util = par.m*par.cp*(par.T_cal - par.T_antes);  % J utiles almacenados
        R.E_el   = par.P*par.t_cal;                         % J electricos consumidos
        R.eta    = R.Q_util/R.E_el;                         % eficiencia electro-termica
    end
    R.tau_min = 1/kc;                                       % constante de tiempo [min]

    % ---- Tareas 1.1 y 1.2: RK4 con 3 pasos vs solucion analitica ----
    F = @(t, u) -kc*(u - par.Tamb);
    Tex = @(t) par.Tamb + (par.T0 - par.Tamb)*exp(-kc*t);
    for i = 1:numel(par.dts)
        [t, U] = rk4_sistema(F, [0 par.tf1], par.dts(i), par.T0);
        te  = Tex(t);
        eps_t = abs((te - U)./te)*100;                      % error relativo % verdadero
        C(i).dt = par.dts(i);  C(i).t = t;  C(i).T = U;  C(i).Tex = te;
        C(i).eps = eps_t;  C(i).emax = max(eps_t);  C(i).erms = sqrt(mean(eps_t.^2));
        C(i).N = numel(t) - 1;
    end
    R.conv = C;
    R.tfino = linspace(0, par.tf1, 400);
    R.Tex_fino = Tex(R.tfino);

    % orden de convergencia observado (pendiente log-log de emax vs dt)
    R.orden = NaN(1, numel(C)-1);
    for i = 1:numel(C)-1
        if C(i).emax > 0 && C(i+1).emax > 0
            R.orden(i) = log(C(i).emax/C(i+1).emax)/log(C(i).dt/C(i+1).dt);
        end
    end

    % tabla en instantes comunes (multiplos de 2 min)
    tt = 0:2:par.tf1;
    if numel(tt) < 2, tt = [0 par.tf1]; end
    M = [tt', Tex(tt)'];
    for i = 1:numel(C)
        idx = round(tt/C(i).dt) + 1;
        idx = min(idx, numel(C(i).t));
        M = [M, C(i).T(idx)', C(i).eps(idx)'];                 %#ok<AGROW>
    end
    R.tabla_conv = M;
end

function [m, s] = estadistica_filas(Y)
% Media y desviacion estandar muestral (n-1) por fila, ignorando NaN.
    ok = ~isnan(Y);
    n  = sum(ok, 2);
    Z  = Y;  Z(~ok) = 0;
    m  = sum(Z, 2)./max(n, 1);
    D  = (Y - repmat(m, 1, size(Y,2))).*ok;
    s  = sqrt(sum(D.^2, 2)./max(n - 1, 1));
end
