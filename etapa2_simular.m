function R = etapa2_simular(p)
% ETAPA2_SIMULAR  Tareas 2.1 y 2.2: sistema acoplado resuelto con RK4 propio.
%   p.m1, p.m2 [kg]; p.k12, p.k2a [1/min]; p.Tamb (aire), p.T0 = T1(0), p.T20 = T2(0) (opcional) [C]; p.tf, p.dt [min]; p.tol [C]
%
%   Tiempos caracteristicos:
%   t_eq   : instante de MINIMA |T1 - T2| dentro de la ventana (criterio de maxima
%            proximidad termica). Si cae en el borde final, T1 y T2 solo se acercan
%            monotonamente (nunca se cruzan) y se reporta el instante final.
%   t_pico : instante en que T2 es maxima (dT2/dt = 0): la "chaqueta" deja de calentarse.
%   t_tol  : primer instante con |T1 - T2| <= p.tol.
    if ~isfield(p, 'T20'), p.T20 = p.Tamb; end      % T2(0): agua del recipiente externo
    [t, U] = rk4_acoplado(p, [0 p.tf], p.dt, p.T0, p.T20);
    T1 = U(1,:);  T2 = U(2,:);  d = abs(T1 - T2);
    [R.dmin, ie] = min(d);
    R.t_eq = t(ie);   R.T_eq = (T1(ie) + T2(ie))/2;   R.ie = ie;
    R.eq_en_borde = (ie == numel(t));
    [R.T2max, ip] = max(T2);
    R.t_pico = t(ip);  R.ip = ip;
    it = find(d <= p.tol, 1, 'first');
    if isempty(it), R.t_tol = NaN; else, R.t_tol = t(it); end
    R.t = t;  R.T1 = T1;  R.T2 = T2;  R.d = d;

    % estimacion del error numerico: comparacion con paso h/2 (extrapolacion de Richardson, orden 4)
    [tb, Ub] = rk4_acoplado(p, [0 p.tf], p.dt/2, p.T0, p.T20);
    Ubi = interp1(tb, Ub', t)';
    R.err_rich = max(abs(Ubi - U), [], 2)/15;     % [T1; T2] errores globales estimados
    % balance de energia (con igual cp): m1 T1 + m2 T2 solo cambia por perdida al aire
    R.T_inf = p.Tamb;
end
