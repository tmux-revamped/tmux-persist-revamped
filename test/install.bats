#!/usr/bin/env bats

# shellcheck source=test/helpers.bash
source "${BATS_TEST_DIRNAME:-.}/helpers.bash"

setup() {
  harness_setup
  ROOT="$(cd "${REVAMPED_TESTS_DIR}/.." && pwd)"
}

complete_words() {
  # shellcheck source=completions/persist-revamped.bash
  source "${ROOT}/completions/persist-revamped.bash"
  COMP_WORDS=("$@")
  COMP_CWORD=$(($# - 1))
  _persist_revamped
  printf '%s\n' "${COMPREPLY[@]}"
}

@test "install - make install puts a working tool, its man page and completions under PREFIX" {
  # Arrange
  local prefix="${BATS_TEST_TMPDIR}/prefix with space"

  # Act
  make -s -C "${ROOT}" install PREFIX="${prefix}"

  # Assert
  run "${prefix}/bin/persist-revamped" version
  [[ "${status}" -eq 0 ]]
  [[ "${lines[0]}" == persist-revamped\ * ]]
  [[ -f "${prefix}/share/man/man1/persist-revamped.1" ]]
  [[ -f "${prefix}/share/bash-completion/completions/persist-revamped" ]]
  [[ -f "${prefix}/share/zsh/site-functions/_persist-revamped" ]]
  [[ -f "${prefix}/share/fish/vendor_completions.d/persist-revamped.fish" ]]
}

@test "install - a second install replaces the first" {
  # Arrange
  local prefix="${BATS_TEST_TMPDIR}/prefix"
  make -s -C "${ROOT}" install PREFIX="${prefix}"
  PREFIX="${prefix}" printf 'stale\n' >"${prefix}/share/persist-revamped/lib/stale.sh"

  # Act
  make -s -C "${ROOT}" install PREFIX="${prefix}"

  # Assert
  [[ ! -e "${prefix}/share/persist-revamped/lib/stale.sh" ]]
  [[ -x "${prefix}/bin/persist-revamped" ]]
}

@test "install - bash completes the commands" {
  # Arrange
  local word=d

  # Act
  run complete_words persist-revamped "${word}"

  # Assert
  [[ "${output}" == $'daemon\ndoctor' ]]
}

@test "install - bash completes the themes after --theme" {
  # Arrange
  local word=no

  # Act
  run complete_words persist-revamped --theme "${word}"

  # Assert
  [[ "${output}" == "nord" ]]
}

fish_complete() {
  fish -c "source \$argv[1]; complete -C \$argv[2]" "${ROOT}/completions/persist-revamped.fish" "$1"
}

@test "install - fish completes the commands" {
  # Arrange
  local line="persist-revamped doct"

  # Act
  run fish_complete "${line}"

  # Assert
  [[ "${status}" -eq 0 ]]
  [[ "${#lines[@]}" -eq 1 ]]
  [[ "${output}" == doctor$'\t'* ]]
}

@test "install - fish completes only the themes after --theme, never a file" {
  # Arrange
  local line="persist-revamped --theme "

  # Act
  run fish_complete "${line}"

  # Assert
  [[ "${status}" -eq 0 ]]
  local names
  names="$(cut -f 1 <<<"${output}")"
  [[ "${names}" == $'catppuccin-latte\ncatppuccin-mocha\ndracula\ngruvbox\nkodougu\nmono\nnord\ntokyo-night' ]]
}
