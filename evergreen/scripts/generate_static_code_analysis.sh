#!/bin/bash

set -o errexit

export SEMGREP_APP_TOKEN=${semgrep_app_token}
echo "Running static code analysis with Semgrep..."
echo "Output sarif file name: ${STATIC_CODE_ANALYSIS_NAME}"

semgrep_config="${semgrep_config:-p/rust}"
semgrep_exclude="${semgrep_exclude:-integration_test}"
echo "Using semgrep config ${semgrep_config}"
echo "Using semgrep exclude ${semgrep_exclude}"

# Setup or use the existing virtualenv for semgrep
if [[ -f "venv/bin/activate" ]]; then
    echo 'using existing virtualenv'
    . venv/bin/activate
else
    echo 'Creating new virtualenv'
    python3 -m virtualenv venv
    echo 'Activating new virtualenv'
    . venv/bin/activate
fi
python3 -m pip install semgrep
# Confirm semgrep version
semgrep --version
set +e
semgrep --config ${semgrep_config} --sarif --exclude "${semgrep_exclude}" --verbose --error --severity=ERROR --sarif-output=${STATIC_CODE_ANALYSIS_NAME} > ${STATIC_CODE_ANALYSIS_NAME}.cmd.verbose.out 2>&1
SCAN_RESULT=$?
set -e

# This adds a timestamp to the SAST file (i.e., this adds `"executionDateTime": <timestamp>` to `runs.invocations`).
set +e
jq --arg ts "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" '(.runs[] | select(has("invocations"))).invocations[0].executionDateTime = $ts' ${STATIC_CODE_ANALYSIS_NAME} > temp.sarif && mv temp.sarif ${STATIC_CODE_ANALYSIS_NAME}
SARIF_RESULT=$?
set -e

# Preserve Semgrep's failure, but do not mask a jq/mv failure if Semgrep passed.
if [[ "${SCAN_RESULT}" -eq 0 && "${SARIF_RESULT}" -ne 0 ]]; then
  SCAN_RESULT=${SARIF_RESULT}
fi

printf '%s\n' "${SCAN_RESULT}" > "${STATIC_CODE_ANALYSIS_NAME}.exit_code"
echo "Semgrep scan completed with result ${SCAN_RESULT}"


# Exit with a failure if the scan found an issue
exit $SCAN_RESULT
