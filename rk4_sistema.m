function [t, U] = rk4_sistema(F, tspan, h, u0)
% RK4_SISTEMA  Runge-Kutta de 4to orden PROPIO para u' = F(t,u) (escalar o vectorial).
%
%   [t, U] = rk4_sistema(F, [t0 tf], h, u0)
%
%   F     : handle @(t,u) que devuelve columna (n x 1) con las pendientes
%   tspan : [t0 tf]       h : tamano de paso (mismo tiempo que t0, tf)
%   u0    : condicion inicial (n x 1)
%   t     : 1 x (N+1)     U : n x (N+1)   (cada columna es u(t_i))
%
%   Pendientes en cada paso (Chapra, cap. 25):
%     k1 = F(t_i,        u_i)
%     k2 = F(t_i + h/2,  u_i + (h/2) k1)
%     k3 = F(t_i + h/2,  u_i + (h/2) k2)
%     k4 = F(t_i + h,    u_i + h k3)
%     u_{i+1} = u_i + (h/6)(k1 + 2 k2 + 2 k3 + k4)
%   Si (tf-t0)/h no es entero, el ultimo paso se acorta para terminar en tf.
    u0 = u0(:);
    t0 = tspan(1);  tf = tspan(2);
    N  = max(1, ceil((tf - t0)/h - 1e-9));
    t  = t0 + (0:N)*h;
    t(end) = tf;
    U = zeros(numel(u0), N+1);
    U(:,1) = u0;
    for i = 1:N
        hi = t(i+1) - t(i);
        k1 = F(t(i),         U(:,i));
        k2 = F(t(i) + hi/2,  U(:,i) + (hi/2)*k1);
        k3 = F(t(i) + hi/2,  U(:,i) + (hi/2)*k2);
        k4 = F(t(i) + hi,    U(:,i) + hi*k3);
        U(:,i+1) = U(:,i) + (hi/6)*(k1 + 2*k2 + 2*k3 + k4);
    end
end
