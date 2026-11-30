"""Julia version specifiers.

`pkg_annotation.version` uses the syntax of a Pkg `[compat]` entry, see
https://pkgdocs.julialang.org/v1/compatibility/. A specifier is one or more
ranges separated by commas and a version matches if it is in any of them:

- `*`: every version.
- `1.2.3`, `^1.2.3`: caret, `[1.2.3, 2.0.0)`. The leftmost non-zero digit is
  fixed, so `0.2.3` is `[0.2.3, 0.3.0)` and `0.0.3` is only `0.0.3`.
- `~1.2.3`: tilde, `[1.2.3, 1.3.0)`. `~1` is `[1.0.0, 2.0.0)`.
- `=1.2.3`: only `1.2.3`. `=1.2` is only `1.2.0`.
- `>=1.2.3`, `≥1.2.3`: `[1.2.3, ∞)`.
- `<1.2.3`: `[0.0.0, 1.2.3)`.
- `1.2 - 3.4`: hyphen, `[1.2.0, 3.5.0)`. The upper bound is inclusive of the
  digits given.

Ranges are compared on `(major, minor, patch)` only. Prerelease and build
suffixes (`1.2.3-DEV`, `1.2.3+0`) are ignored, as Pkg does.
"""

def _parse_bound(text):
    """Parse `1`, `1.2` or `1.2.3` into a list of up to three ints, or `None`."""
    text = text.strip()
    if text.startswith("v"):
        text = text[1:]
    digits = []
    for part in text.split("."):
        if not part.isdigit():
            return None
        digits.append(int(part))
    if len(digits) > 3:
        return None
    return digits

def _pad(digits):
    """The lowest `(major, minor, patch)` with the given leading digits."""
    return tuple(digits + [0] * (3 - len(digits)))

def _bump(digits, index):
    """The exclusive upper bound just past `digits` when `digits[index]` is the last one fixed."""
    return tuple(digits[:index] + [digits[index] + 1] + [0] * (2 - index))

def _caret_upper(digits):
    for index in range(len(digits)):
        if digits[index] != 0:
            return _bump(digits, index)
    return _bump(digits, len(digits) - 1)

def _tilde_upper(digits):
    return _bump(digits, min(len(digits) - 1, 1))

# Longer operators first so `>=` is not read as `>` followed by `=`.
_OPERATORS = [">=", "≥", "<", "=", "^", "~"]

def _parse_range(text):
    """Parse one range.

    Returns:
        struct: `lower` (inclusive tuple) and `upper` (exclusive tuple or `None`),
            or `None` if `text` is not a range.
    """
    text = text.strip()

    if " - " in text:
        lower, _, upper = text.partition(" - ")
        lower = _parse_bound(lower)
        upper = _parse_bound(upper)
        if lower == None or upper == None:
            return None
        return struct(lower = _pad(lower), upper = _bump(upper, len(upper) - 1))

    operator = ""
    for candidate in _OPERATORS:
        if text.startswith(candidate):
            operator = candidate
            text = text[len(candidate):]
            break

    digits = _parse_bound(text)
    if digits == None:
        return None

    if operator == ">=" or operator == "≥":
        return struct(lower = _pad(digits), upper = None)
    if operator == "<":
        return struct(lower = (0, 0, 0), upper = _pad(digits))
    if operator == "=":
        # `=1.2` is exactly `1.2.0`, not `1.2.*`.
        padded = list(_pad(digits))
        return struct(lower = tuple(padded), upper = _bump(padded, 2))
    if operator == "~":
        return struct(lower = _pad(digits), upper = _tilde_upper(digits))
    return struct(lower = _pad(digits), upper = _caret_upper(digits))

def parse_version_spec(spec):
    """Parse a Julia version specifier.

    Args:
        spec (str): The specifier, for example `1.2`, `~1.2.3` or `>=1, <3`.

    Returns:
        struct: With the fields:
            - `ranges` (list): `struct(lower, upper)` values where `lower` is an
              inclusive `(major, minor, patch)` tuple and `upper` an exclusive
              one, or `None` for no upper bound. `None` when `spec` is invalid.
            - `error` (str): Why `spec` is invalid, or `None`.
    """
    if spec.strip() == "*":
        return struct(ranges = [struct(lower = (0, 0, 0), upper = None)], error = None)

    ranges = []
    for text in spec.split(","):
        if not text.strip():
            return struct(ranges = None, error = "`{}` has an empty range".format(spec))
        version_range = _parse_range(text)
        if version_range == None:
            return struct(ranges = None, error = "`{}` is not a Julia version specifier (expected `*`, `1.2`, `~1.2.3`, `=1.2.3`, `>=1.2`, `<2`, `1.2 - 1.4` or a comma separated list of these)".format(text.strip()))
        ranges.append(version_range)
    return struct(ranges = ranges, error = None)

def parse_version(version):
    """Parse a Julia version number.

    Args:
        version (str): A version such as `1.2.3`, `v1.2` or `1.2.3+0`.

    Returns:
        tuple: `(major, minor, patch)`, or `None` if `version` is not a version number.
    """
    digits = _parse_bound(version.partition("+")[0].partition("-")[0])
    if digits == None:
        return None
    return _pad(digits)

def version_matches(ranges, version):
    """Whether a version is in any of the ranges of a parsed specifier.

    Args:
        ranges (list): The `ranges` of `parse_version_spec`.
        version (str): The version to test. A string that is not a version number matches nothing.

    Returns:
        bool: Whether `version` matches.
    """
    parsed = parse_version(version)
    if parsed == None:
        return False
    for version_range in ranges:
        if parsed >= version_range.lower and (version_range.upper == None or parsed < version_range.upper):
            return True
    return False
