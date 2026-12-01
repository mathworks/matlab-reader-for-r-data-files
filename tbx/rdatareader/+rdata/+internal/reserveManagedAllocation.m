function reserveManagedAllocation(options,bytes,stage)
%reserveManagedAllocation - Check a named estimate before managed allocation
%   reserveManagedAllocation(OPTIONS,BYTES,STAGE) uses the shared budget.

% Copyright 2026 The MathWorks, Inc.

options = rdata.internal.validationOptions(options);
options.State.reserveAllocation(bytes,options.Limits,stage)
end
