classdef inheritedClassPolicyTest < matlab.unittest.TestCase
    %inheritedClassPolicyTest - Verify ordered inheritance and base-data losses
    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        subclass = {"custom_date", "custom_frame", "custom_integer64", "custom_factor", "custom_posixct", "custom_ts"}
        format = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        conflict = {"conflict_ct_date", "conflict_date_ct", "conflict_factor_date", ...
            "conflict_integer_date", "bad_factor_chain", "bad_posix_chain"}
        policy = {"warn", "error", "storage"}
        preserve = {"error", "opaque", "raw"}
        verified = {"asis_date", "verified_ordered", "verified_posixct", "verified_tibble", "verified_mts"}
        period = {"yearmon","yearqtr","yearmonth","yearquarter","yearweek"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateReviewFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testPeriodSubclassesMatchBase(testCase,period)
            base = readrds(fixture(testCase,"period_"+period+"_base","xdr_v2"));
            file = fixture(testCase,"period_"+period+"_custom","xdr_v2");
            [value,metadata] = readrds(file,UnmappedClassAction="storage");
            info = rdatainfo(file);
            testCase.verifyEqual(value,base)
            testCase.verifyEqual(metadata.RClass(1),"custom_period")
            testCase.verifyEqual(metadata.ConversionStatus,"storage-only")
            testCase.verifyEqual(info.Objects.ConversionStatus,"storage-only")
            testCase.verifyWarning(@() readrds(file),"rdata:UnmappedRClass")
            testCase.verifyError(@() readrds(file,UnmappedClassAction="error"),"rdata:UnmappedRClass")
        end

        function testAsIsPeriodKeepsVerifiedSemantics(testCase,period)
            base = readrds(fixture(testCase,"period_"+period+"_base","xdr_v2"));
            file = fixture(testCase,"period_"+period+"_asis","xdr_v2");
            value = readrds(file,UnmappedClassAction="error");
            testCase.verifyEqual(value,base)
        end

        function testConflictingAndMalformedPeriods(testCase,policy,preserve)
            conflictFile = fixture(testCase,"period_conflict","xdr_v2");
            bad = fixture(testCase,"period_bad_storage","xdr_v2");
            testCase.verifyError(@() readrds(conflictFile,UnmappedClassAction=policy,PreserveUnsupported=preserve), ...
                "rdata:InvalidClassPayload")
            testCase.verifyError(@() readrds(bad,UnmappedClassAction=policy,PreserveUnsupported=preserve), ...
                "rdata:InvalidClassPayload")
        end

        function testSubclassStrict(testCase,subclass,format)
            file = fixture(testCase,subclass,format);
            testCase.verifyError(@() readrds(file,UnmappedClassAction="error"),"rdata:UnmappedRClass")
        end

        function testSubclassStorageAndInspection(testCase,subclass,format)
            file = fixture(testCase,subclass,format);
            [value,metadata] = readrds(file,UnmappedClassAction="storage");
            info = rdatainfo(file);
            testCase.verifyNotEmpty(value)
            testCase.verifyEqual(metadata.ConversionStatus,"storage-only")
            testCase.verifyEqual(info.Objects.ConversionStatus,"storage-only")
            testCase.verifyEqual(info.Objects.Diagnostic,"rdata:StorageOnlyConversion")
            testCase.verifyTrue(contains(join(info.Warnings),metadata.RClass(1)))
        end

        function testSubclassDefaultWarns(testCase,subclass)
            file = fixture(testCase,subclass,"xdr_v2");
            testCase.verifyWarning(@() readrds(file),"rdata:UnmappedRClass")
        end

        function testConflictsFailEveryPolicy(testCase,conflict,policy,preserve)
            file = fixture(testCase,conflict,"xdr_v2");
            testCase.verifyError(@() readrds(file,UnmappedClassAction=policy,PreserveUnsupported=preserve), ...
                "rdata:InvalidClassPayload")
        end

        function testVerifiedInheritanceStaysNative(testCase,verified)
            file = fixture(testCase,verified,"xdr_v3");
            testCase.verifyWarningFree(@() readrds(file,UnmappedClassAction="error"))
            [~,metadata] = readrds(file,UnmappedClassAction="error");
            testCase.verifyEqual(metadata.ConversionStatus,"native")
        end

        function testDateBaseAndOriginalClass(testCase)
            [value,metadata] = readrds(fixture(testCase,"custom_date","xdr_v2"),UnmappedClassAction="storage");
            testCase.verifyEqual(value,datetime(1970,1,[1;2]))
            testCase.verifyEqual(metadata.RClass,["custom_date";"Date"])
        end

        function testExactIntegerSubclass(testCase)
            value = readrds(fixture(testCase,"custom_integer64","xdr_v2"),UnmappedClassAction="storage");
            testCase.verifyEqual(value,[bitshift(int64(1),53)+1;int64(-1)])
        end

        function testStrictTableAndWorkspaceEntryPoints(testCase)
            frame = fixture(testCase,"custom_frame","xdr_v2");
            workspace = fullfile(testCase.FixtureRoot,"rdata","custom_classes_xdr_v2.rda");
            testCase.verifyError(@() rdata2table(frame,UnmappedClassAction="error"),"rdata:UnmappedRClass")
            testCase.verifyError(@() readrdata(workspace,UnmappedClassAction="error"),"rdata:UnmappedRClass")
            testCase.verifyWarning(@() readrdata(workspace),"rdata:UnmappedRClass")
        end

        function testRuntimeClassAttributesStayInert(testCase)
            file = fixture(testCase,"classified_closure","xdr_v3");
            value = readrds(file,PreserveUnsupported="opaque");
            info = rdatainfo(file);
            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.RClass,["Date";"POSIXct"])
            testCase.verifyEqual(info.Objects.ConversionStatus,"unsupported")
            testCase.verifyError(@() readrds(file),"rdata:UnsupportedRType")
        end
    end
end

function file = fixture(testCase,id,format)
file = fullfile(testCase.FixtureRoot,"rds",id+"_"+format+".rds");
end
