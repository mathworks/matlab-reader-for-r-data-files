function fixtureRoot = generateSyntheticFixtures(projectRoot, options)
%GENERATESYNTHETICFIXTURES Generate deterministic R fixtures for tests.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
    options.OutputFolder (1,1) string = ""
end

fixtureRoot = options.OutputFolder;
if strlength(fixtureRoot) == 0
    fixtureRoot = fullfile(projectRoot, "tests", "testdata", "synthetic");
end
manifestFile = fullfile(fixtureRoot, "manifest.json");
if ~options.Force && isfile(manifestFile) && requiredFixturesExist(fixtureRoot)
    return
end

rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript was not found. Set RDATA_RSCRIPT to the Rscript executable.")
end

scriptFile = fullfile(projectRoot, "tests", "tools", "generateSyntheticFixtures.R");
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + ...
    rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:FixtureGenerationFailed", ...
        "R fixture generation failed with status %d: %s", status, output)
end
end

function tf = requiredFixturesExist(fixtureRoot)
requiredFiles = [
    fullfile(fixtureRoot, "manifest.json")
    fullfile(fixtureRoot, "rds", "duplicate_columns.rds")
    fullfile(fixtureRoot, "rds", "duplicate_list.rds")
    fullfile(fixtureRoot, "rds", "reserved_column.rds")
    fullfile(fixtureRoot, "rds", "empty_column.rds")
    fullfile(fixtureRoot, "rds", "timetable_metadata.rds")
    fullfile(fixtureRoot, "rds", "timetable_custom_time.rds")
    fullfile(fixtureRoot, "rds", "altrep_sequence.rds")
    fullfile(fixtureRoot, "rds", "array_3d.rds")
    fullfile(fixtureRoot, "rds", "base_environment.rds")
    fullfile(fixtureRoot, "rds", "bytes_vector.rds")
    fullfile(fixtureRoot, "rds", "character_empty_vector.rds")
    fullfile(fixtureRoot, "rds", "character_vector.rds")
    fullfile(fixtureRoot, "rds", "complex_vector.rds")
    fullfile(fixtureRoot, "rds", "date_vector.rds")
    fullfile(fixtureRoot, "rds", "difftime_seconds.rds")
    fullfile(fixtureRoot, "rds", "empty_environment.rds")
    fullfile(fixtureRoot, "rds", "formula_object.rds")
    fullfile(fixtureRoot, "rds", "function_object.rds")
    fullfile(fixtureRoot, "rds", "global_environment.rds")
    fullfile(fixtureRoot, "rds", "integer_vector.rds")
    fullfile(fixtureRoot, "rds", "integer_vector_ascii.rds")
    fullfile(fixtureRoot, "rds", "integer_vector_bzip2.rds")
    fullfile(fixtureRoot, "rds", "integer_vector_gzip.rds")
    fullfile(fixtureRoot, "rds", "integer_vector_v2.rds")
    fullfile(fixtureRoot, "rds", "integer_vector_xz.rds")
    fullfile(fixtureRoot, "rds", "implicit_columns_data_frame.rds")
    fullfile(fixtureRoot, "rds", "invalid_name_data_frame.rds")
    fullfile(fixtureRoot, "rds", "invalid_name_list.rds")
    fullfile(fixtureRoot, "rds", "latin1_vector.rds")
    fullfile(fixtureRoot, "rds", "list_with_data_frame.rds")
    fullfile(fixtureRoot, "rds", "list_with_function.rds")
    fullfile(fixtureRoot, "rds", "logical_vector.rds")
    fullfile(fixtureRoot, "rds", "named_integer.rds")
    fullfile(fixtureRoot, "rds", "named_list.rds")
    fullfile(fixtureRoot, "rds", "nested_list.rds")
    fullfile(fixtureRoot, "rds", "numeric_matrix.rds")
    fullfile(fixtureRoot, "rds", "ordered_factor.rds")
    fullfile(fixtureRoot, "rds", "posixct_london.rds")
    fullfile(fixtureRoot, "rds", "posixct_utc.rds")
    fullfile(fixtureRoot, "rds", "posixlt_object.rds")
    fullfile(fixtureRoot, "rds", "parser_records_xdr_v2.rds")
    fullfile(fixtureRoot, "rds", "parser_records_xdr_v3.rds")
    fullfile(fixtureRoot, "rds", "parser_records_native_v2.rds")
    fullfile(fixtureRoot, "rds", "parser_records_native_v3.rds")
    fullfile(fixtureRoot, "rds", "parser_records_gzip_v2.rds")
    fullfile(fixtureRoot, "rds", "parser_records_gzip_v3.rds")
    fullfile(fixtureRoot, "rdata", "parser_workspace.rda")
    fullfile(fixtureRoot, "rds", "metadata_tree.rds")
    fullfile(fixtureRoot, "rds", "metadata_matrix.rds")
    fullfile(fixtureRoot, "rds", "metadata_partial_names.rds")
    fullfile(fixtureRoot, "rds", "metadata_list_column.rds")
    fullfile(fixtureRoot, "rds", "metadata_nested_table.rds")
    fullfile(fixtureRoot, "rds", "metadata_labels.rds")
    fullfile(fixtureRoot, "rds", "metadata_inert_attribute.rds")
    fullfile(fixtureRoot, "rds", "metadata_unicode.rds")
    fullfile(fixtureRoot, "rds", "metadata_snapshot.rds")
    fullfile(fixtureRoot, "rds", "class_custom_numeric.rds")
    fullfile(fixtureRoot, "rds", "class_custom_model.rds")
    fullfile(fixtureRoot, "rds", "class_custom_mix.rds")
    fullfile(fixtureRoot, "rds", "class_indexed_ts.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_date.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_frame.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_integer64.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_posixct.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_posixlt.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_difftime.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_factor.rds")
    fullfile(fixtureRoot, "rds", "class_invalid_sparse.rds")
    fullfile(fixtureRoot, "rds", "ts_quarterly.rds")
    fullfile(fixtureRoot, "rds", "ts_monthly.rds")
    fullfile(fixtureRoot, "rds", "ts_noncalendar.rds")
    fullfile(fixtureRoot, "rds", "ts_invalid_tsp.rds")
    fullfile(fixtureRoot, "rds", "class_indexed_unknown.rds")
    fullfile(fixtureRoot, "rdata", "ts_workspace.rda")
    fullfile(fixtureRoot, "rdata", "class_workspace.rda")
    fullfile(fixtureRoot, "rdata", "metadata_workspace.rda")
    fullfile(fixtureRoot, "rds", "raw_vector.rds")
    fullfile(fixtureRoot, "rds", "real_vector.rds")
    fullfile(fixtureRoot, "rds", "simple_data_frame.rds")
    fullfile(fixtureRoot, "rds", "simple_factor.rds")
    fullfile(fixtureRoot, "rds", "tibble_like.rds")
    fullfile(fixtureRoot, "rds", "unnamed_list.rds")
    fullfile(fixtureRoot, "rdata", "primitive_workspace.rda")
    fullfile(fixtureRoot, "rdata", "primitive_workspace_gzip.rda")
    fullfile(fixtureRoot, "rdata", "primitive_workspace_v2.rda")
    fullfile(fixtureRoot, "rdata", "single_table_workspace.rda")
];
tsIds = ["ts_quarterly", "ts_monthly", "ts_annual", "ts_noncalendar", "ts_integer", ...
    "ts_one_column", "ts_one_row", "ts_long"];
variants = reshape(tsIds(:) + ["", "_v2"] + ".rds", [], 1);
requiredFiles = [requiredFiles; fullfile(fixtureRoot, "rds", variants); ...
    fullfile(fixtureRoot, "rds", ["ts_off_grid.rds"; "ts_huge_calendar.rds"; "ts_invalid_frequency.rds"; "ts_empty.rds"])];
tf = all(isfile(requiredFiles));
frameIds = ["frame_matrix_col", "frame_matrix_first", "frame_zero_rows", "frame_zero_columns", ...
    "frame_zero_width_col", "frame_named_list_col", "frame_bad_heights", "frame_rank_one", ...
    "frame_compact_negative", "frame_compact_positive", "frame_duplicate_rows", "frame_missing_rows", ...
    "frame_row_limit", "frame_no_rows", "frame_no_rows_empty"];
tf = tf && all(isfile(fullfile(fixtureRoot, "rds", frameIds + ".rds")));
end
