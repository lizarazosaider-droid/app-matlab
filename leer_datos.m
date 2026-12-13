function [t, Y, simulado] = leer_datos(archivo, unidad)
% LEER_DATOS  Lee un .csv/.txt/.xlsx con la 1a columna = tiempo y las demas = repeticiones.
%   Formato esperado (la fila de encabezado es opcional; lineas '#' = comentarios en CSV):
%       t_min, T_rep1_C, T_rep2_C, T_rep3_C
%       0.0,   41.0,     41.0,     41.0
%       0.5,   40.6,     40.7,     40.5
%   unidad : 'min' (por defecto) o 's'. La salida t SIEMPRE se entrega en minutos.
%   simulado : true si el archivo declara 'SIMULAD' (plantilla de ejemplo): borre esa
%              linea de comentario cuando reemplace los datos por mediciones reales.
    if nargin < 2, unidad = 'min'; end
    [~, nombre, ext] = fileparts(archivo);
    ext = lower(ext);
    simulado = false;
    switch ext
        case {'.csv', '.txt', '.dat'}
            txt = fileread(archivo);
            simulado = ~isempty(strfind(upper(txt(1:min(end, 2000))), 'SIMULAD'));
            M = readmatrix(archivo, 'CommentStyle', '#');
        case {'.xlsx', '.xls'}
            M = readmatrix(archivo);
            simulado = ~isempty(strfind(upper(nombre), 'SIMULAD'));
        otherwise
            error('Formato no soportado (%s). Use .csv, .txt o .xlsx.', ext);
    end
    M(all(isnan(M), 2), :) = [];
    M(:, all(isnan(M), 1)) = [];
    if size(M, 2) < 2, error('El archivo debe tener al menos 2 columnas: tiempo y una temperatura.'); end
    M(isnan(M(:,1)), :) = [];
    [~, ord] = sort(M(:,1));
    M = M(ord, :);
    t = M(:,1);
    Y = M(:,2:end);
    if strcmpi(unidad, 's'), t = t/60; end
    if numel(t) < 5, warning('Muy pocos datos (%d). El proyecto pide al menos 25 pares.', numel(t)); end
    if numel(t) < 25, warning('Hay %d pares (el proyecto pide >= 25).', numel(t)); end
end
