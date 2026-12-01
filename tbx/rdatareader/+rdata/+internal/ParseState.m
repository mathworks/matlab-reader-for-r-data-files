classdef ParseState < handle
    %ParseState - Track parsed records and inert reference slots
    %   STATE = ParseState creates state shared by recursive parsing.
    %   Runtime references retain their identity without expanding cycles.
    %
    %   ParseState functions:
    %       incrementObjectCount - Charge a parsed record
    %       reserveReference     - Reserve a typed reference slot
    %       completeReference    - Complete a reserved slot
    %       getReference         - Resolve a symbol or inert record type
    %       reserveAllocation    - Charge a conservative allocation estimate
    %       recordExpansion      - Record bounded decompressed bytes
    %       recordMetadataNode   - Count requested metadata nodes
    %
    %   ParseState properties:
    %       References        - Completed reference records
    %       ReferenceTypes    - Registered R types
    %       ReferenceComplete - Completed slots
    %       ObjectCount       - Parsed record count
    %       ReferenceUses     - Resolved reference count
    %       EstimatedAllocationBytes - Cumulative conservative estimate
    %       DecompressedBytes        - Bytes produced by bounded expansion
    %       MetadataNodes            - Requested metadata nodes

    % Copyright 2026 The MathWorks, Inc.

    properties (SetAccess = private)
        References cell = cell(0, 1) % Completed reference records
        ReferenceTypes (:,1) string = strings(0, 1) % Registered R types
        ReferenceComplete (:,1) logical = false(0, 1) % Completed slots
        ObjectCount (1,1) double = 0 % Parsed record count
        ReferenceUses (1,1) double = 0 % Resolved reference count
        EstimatedAllocationBytes (1,1) double = 0 % Cumulative conservative estimate
        DecompressedBytes (1,1) double = 0 % Bytes produced by bounded expansion
        MetadataNodes (1,1) double = 0 % Requested metadata nodes
        UnmappedClasses (:,1) string = strings(0, 1) % Stored class diagnostics
        UnmappedPaths (:,1) string = strings(0, 1) % Corresponding source paths
        ClassWarningEmitted (1,1) logical = false % One warning per import state
        LastAllocationStage (1,1) string = "" % Named pre-allocation checkpoint
        PosixltMaterializations (1,1) double = 0 % Validated civil-time arrays
        PeriodMaterializations (1,1) double = 0 % Validated period arrays
    end

    methods
        function incrementObjectCount(state, limits)
            %incrementObjectCount - Charge one parsed record
            %   incrementObjectCount(STATE,LIMITS) checks the record budget.
            state.ObjectCount = state.ObjectCount + 1;
            if state.ObjectCount > limits.MaxObjectCount
                error("rdata:ObjectLimitExceeded", ...
                    "R serialization object count exceeds the configured importer limit.")
            end
            state.reserveAllocation(768, limits)
        end

        function reserveAllocation(state, numBytes, limits, stage)
            %reserveAllocation - Check the aggregate estimate before allocation
            %   reserveAllocation(STATE,N,LIMITS) charges N estimated bytes.
            arguments
                state (1,1) rdata.internal.ParseState
                numBytes (1,1) {mustBeNumeric, mustBeReal, mustBeFinite, mustBeInteger, mustBeNonnegative}
                limits (1,1) struct
                stage (1,1) string = "unspecified"
            end
            state.LastAllocationStage = stage;
            if isfield(limits, "MaxEstimatedAllocationBytes")
                limit = limits.MaxEstimatedAllocationBytes;
            else
                limit = rdata.internal.defaultLimits().MaxEstimatedAllocationBytes;
            end
            if numBytes > limit - state.EstimatedAllocationBytes
                error("rdata:AllocationLimitExceeded", "Estimated importer allocations exceed the configured budget.")
            end
            state.EstimatedAllocationBytes = state.EstimatedAllocationBytes + double(numBytes);
        end

        function recordMaterialization(state, kind)
            %recordMaterialization - Count budgeted temporal materialization
            switch kind
                case "posixlt"
                    state.PosixltMaterializations = state.PosixltMaterializations + 1;
                case "period"
                    state.PeriodMaterializations = state.PeriodMaterializations + 1;
                otherwise
                    error("rdata:InvalidOption", "Unknown materialization counter.")
            end
        end

        function recordExpansion(state, totalBytes)
            %recordExpansion - Record bytes already produced by the decoder
            %   recordExpansion(STATE,N) records N bounded output bytes.
            state.DecompressedBytes = totalBytes;
        end

        function recordMetadataNode(state)
            %recordMetadataNode - Count one requested metadata node
            %   recordMetadataNode(STATE) records metadata construction.
            state.MetadataNodes = state.MetadataNodes + 1;
        end

        function recordUnmappedClass(state, classes, path, limits)
            %recordUnmappedClass - Retain class/path loss diagnostics
            %   recordUnmappedClass(STATE,CLASSES,PATH,LIMITS) aggregates one
            %   source object's class interpretation without reconstruction.
            state.reserveAllocation(64*numel(classes) + 2*strlength(path), limits)
            state.UnmappedClasses = [state.UnmappedClasses; classes(:)];
            state.UnmappedPaths = [state.UnmappedPaths; string(path)];
        end

        function emit = takeClassWarning(state)
            %takeClassWarning - Reserve the once-per-import warning emission
            %   EMIT = takeClassWarning(STATE) is true once for collected data.
            emit = ~state.ClassWarningEmitted && ~isempty(state.UnmappedClasses);
            if emit
                state.ClassWarningEmitted = true;
            end
        end

        function index = reserveReference(state, type, limits)
            %reserveReference - Reserve a slot before reading its children
            %   INDEX = reserveReference(STATE,TYPE,LIMITS) registers TYPE.
            arguments
                state (1,1) rdata.internal.ParseState
                type (1,1) string
                limits (1,1) struct
            end
            allowedTypes = ["SYMSXP", "ENVSXP", "EXTPTRSXP", ...
                "WEAKREFSXP", "PACKAGESXP", "NAMESPACESXP"];
            if ~ismember(type, allowedTypes)
                error("rdata:InvalidReference", "R type '%s' cannot occupy a reference slot.", type)
            end
            limit = referenceLimit(limits, "MaxReferenceCount");
            if numel(state.References) >= limit
                error("rdata:ReferenceLimitExceeded", "R reference count exceeds the configured limit.")
            end
            index = numel(state.References) + 1;
            state.reserveAllocation(64, limits)
            state.References{index, 1} = [];
            state.ReferenceTypes(index, 1) = type;
            state.ReferenceComplete(index, 1) = false;
        end

        function completeReference(state, index, robj)
            %completeReference - Complete one reserved reference slot
            %   completeReference(STATE,INDEX,ROBJ) records the parsed value.
            arguments
                state (1,1) rdata.internal.ParseState
                index (1,1) {mustBeNumeric, mustBeReal}
                robj (1,1) struct
            end
            state.validateIndex(index)
            if state.ReferenceComplete(index) || robj.Type ~= state.ReferenceTypes(index)
                error("rdata:InvalidReference", ...
                    "R reference slot %d has an inconsistent type or state.", index)
            end
            state.References{index} = robj;
            state.ReferenceComplete(index) = true;
        end

        function [robj, type] = getReference(state, index, limits)
            %getReference - Resolve a symbol or obtain an inert record type
            %   [ROBJ,TYPE] = getReference(STATE,INDEX,LIMITS) resolves a slot.
            %   ROBJ is empty for runtime types; their IDs remain inert.
            arguments
                state (1,1) rdata.internal.ParseState
                index (1,1) {mustBeNumeric, mustBeReal}
                limits (1,1) struct
            end
            state.validateIndex(index)
            state.ReferenceUses = state.ReferenceUses + 1;
            if state.ReferenceUses > referenceLimit(limits, "MaxReferenceUses")
                error("rdata:ReferenceUseLimitExceeded", "R reference uses exceed the configured limit.")
            end
            type = state.ReferenceTypes(index);
            if type == "SYMSXP"
                if ~state.ReferenceComplete(index)
                    error("rdata:InvalidReference", "R symbol reference %d is incomplete.", index)
                end
                robj = state.References{index};
            else
                robj = [];
            end
        end
    end

    methods (Access = private)
        function validateIndex(state, index)
            %validateIndex - Reject invalid indexes before cell access
            if ~isfinite(index) || fix(index) ~= index || ...
                    index < 1 || index > numel(state.References)
                error("rdata:InvalidReference", ...
                    "R serialization reference index %g is outside the registered table.", index)
            end
        end
    end
end

function limit = referenceLimit(limits, name)
%referenceLimit - Return a configured or legacy reference budget
if isfield(limits, name)
    limit = limits.(name);
else
    limit = limits.MaxObjectCount;
end
end
