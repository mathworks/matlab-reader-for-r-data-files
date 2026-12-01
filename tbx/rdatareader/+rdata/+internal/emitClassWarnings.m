function emitClassWarnings(options)
%emitClassWarnings - Emit one aggregated storage-only warning per import
%   emitClassWarnings(OPTIONS) reports unmapped classes and source paths
%   only when UnmappedClassAction is warn and diagnostics were collected.

% Copyright 2026 The MathWorks, Inc.

if ~isfield(options, "State") || ~isfield(options, "UnmappedClassAction") || ...
        options.UnmappedClassAction ~= "warn" || isempty(options.State.UnmappedClasses)
    return
end
if ~options.State.takeClassWarning()
    return
end
classes = unique(options.State.UnmappedClasses, "stable");
paths = unique(options.State.UnmappedPaths, "stable");
warning("rdata:UnmappedRClass", ...
    "Converted stored data without R class behavior for %s at %s.", join(classes, ", "), join(paths, ", "))
end
