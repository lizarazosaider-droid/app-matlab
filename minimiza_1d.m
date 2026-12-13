function [kopt, fopt, kg, fg] = minimiza_1d(fun, klo, khi, ng)
% MINIMIZA_1D  Minimiza fun(k) en [klo, khi]: barrido logaritmico (robusto) y
% refinamiento con fminbnd (base MATLAB, sin toolboxes) alrededor del minimo.
    kg = logspace(log10(klo), log10(khi), ng);
    fg = zeros(1, ng);
    for i = 1:ng, fg(i) = fun(kg(i)); end
    [~, i] = min(fg);
    a = kg(max(i-1, 1));  b = kg(min(i+1, ng));
    [kopt, fopt] = fminbnd(fun, a, b, optimset('TolX', 1e-12));
end
