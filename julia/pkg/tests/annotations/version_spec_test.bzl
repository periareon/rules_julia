"""Unit tests for Julia version specifiers."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//julia/pkg/private:version_spec.bzl", "parse_version", "parse_version_spec", "version_matches")

def _matches(spec, version):
    parsed = parse_version_spec(spec)
    if parsed.error:
        fail(parsed.error)
    return version_matches(parsed.ranges, version)

def _assert_matches(env, spec, versions):
    for version in versions:
        asserts.true(env, _matches(spec, version), "`{}` should match {}".format(spec, version))

def _assert_rejects(env, spec, versions):
    for version in versions:
        asserts.false(env, _matches(spec, version), "`{}` should not match {}".format(spec, version))

def _wildcard_test_impl(ctx):
    env = unittest.begin(ctx)

    _assert_matches(env, "*", ["0.0.0", "1.2.3", "99.0.0", "1.2.3+0"])
    _assert_matches(env, " * ", ["1.2.3"])

    return unittest.end(env)

def _caret_test_impl(ctx):
    env = unittest.begin(ctx)

    # The examples of the Pkg compatibility docs.
    _assert_matches(env, "1.2.3", ["1.2.3", "1.2.4", "1.9.0"])
    _assert_rejects(env, "1.2.3", ["1.2.2", "2.0.0"])
    _assert_matches(env, "^1.2.3", ["1.2.3", "1.9.0"])
    _assert_matches(env, "1.2", ["1.2.0", "1.3.0"])
    _assert_rejects(env, "1.2", ["1.1.9", "2.0.0"])
    _assert_matches(env, "1", ["1.0.0", "1.99.99"])
    _assert_rejects(env, "1", ["0.9.0", "2.0.0"])

    # The leftmost non-zero digit is fixed.
    _assert_matches(env, "0.2.3", ["0.2.3", "0.2.9"])
    _assert_rejects(env, "0.2.3", ["0.2.2", "0.3.0"])
    _assert_matches(env, "0.0.3", ["0.0.3"])
    _assert_rejects(env, "0.0.3", ["0.0.2", "0.0.4"])
    _assert_matches(env, "0.0", ["0.0.0", "0.0.9"])
    _assert_rejects(env, "0.0", ["0.1.0"])
    _assert_matches(env, "0", ["0.0.0", "0.9.9"])
    _assert_rejects(env, "0", ["1.0.0"])

    return unittest.end(env)

def _tilde_test_impl(ctx):
    env = unittest.begin(ctx)

    _assert_matches(env, "~1.2.3", ["1.2.3", "1.2.9"])
    _assert_rejects(env, "~1.2.3", ["1.2.2", "1.3.0"])
    _assert_matches(env, "~1.2", ["1.2.0", "1.2.9"])
    _assert_rejects(env, "~1.2", ["1.1.9", "1.3.0"])
    _assert_matches(env, "~1", ["1.0.0", "1.9.9"])
    _assert_rejects(env, "~1", ["2.0.0"])

    return unittest.end(env)

def _equality_and_inequality_test_impl(ctx):
    env = unittest.begin(ctx)

    _assert_matches(env, "=1.2.3", ["1.2.3"])
    _assert_rejects(env, "=1.2.3", ["1.2.2", "1.2.4"])
    _assert_matches(env, "=1.2", ["1.2.0"])
    _assert_rejects(env, "=1.2", ["1.2.1"])

    _assert_matches(env, ">=1.2.3", ["1.2.3", "9.0.0"])
    _assert_rejects(env, ">=1.2.3", ["1.2.2"])
    _assert_matches(env, "≥ 1.2.3", ["1.2.3", "9.0.0"])
    _assert_rejects(env, "≥ 1.2.3", ["1.2.2"])
    _assert_matches(env, ">= 1.2", ["1.2.0"])
    _assert_rejects(env, ">= 1.2", ["1.1.9"])

    _assert_matches(env, "<1.2.3", ["0.0.0", "1.2.2"])
    _assert_rejects(env, "<1.2.3", ["1.2.3"])
    _assert_matches(env, "< 2", ["1.9.9"])
    _assert_rejects(env, "< 2", ["2.0.0"])

    return unittest.end(env)

def _hyphen_and_union_test_impl(ctx):
    env = unittest.begin(ctx)

    _assert_matches(env, "1.2.3 - 4.5.6", ["1.2.3", "4.5.6"])
    _assert_rejects(env, "1.2.3 - 4.5.6", ["1.2.2", "4.5.7"])
    _assert_matches(env, "0.2 - 0.5", ["0.2.0", "0.5.9"])
    _assert_rejects(env, "0.2 - 0.5", ["0.1.9", "0.6.0"])
    _assert_matches(env, "0.2 - 0", ["0.2.0", "0.9.9"])
    _assert_rejects(env, "0.2 - 0", ["1.0.0"])

    _assert_matches(env, "1.2, 2.0", ["1.2.0", "1.9.9", "2.0.0", "2.9.9"])
    _assert_rejects(env, "1.2, 2.0", ["1.1.9", "3.0.0"])

    # A comma is a union, never an intersection.
    _assert_matches(env, ">=2, <1", ["0.9.9", "2.0.0"])
    _assert_rejects(env, ">=2, <1", ["1.5.0"])

    return unittest.end(env)

def _versions_test_impl(ctx):
    env = unittest.begin(ctx)

    asserts.equals(env, (1, 2, 3), parse_version("1.2.3"))
    asserts.equals(env, (1, 2, 0), parse_version("v1.2"))

    # Prerelease and build suffixes are ignored, as Pkg does.
    asserts.equals(env, (1, 2, 3), parse_version("1.2.3+0"))
    asserts.equals(env, (1, 2, 3), parse_version("1.2.3-DEV"))
    asserts.equals(env, (1, 2, 3), parse_version("1.2.3-rc1+build"))
    _assert_matches(env, "=1.2.3", ["1.2.3+0", "1.2.3-DEV"])

    asserts.equals(env, None, parse_version(""))
    asserts.equals(env, None, parse_version("1.2.3.4"))
    asserts.equals(env, None, parse_version("one"))
    _assert_rejects(env, ">=0", ["", "one"])

    return unittest.end(env)

def _invalid_test_impl(ctx):
    env = unittest.begin(ctx)

    for spec in ["", " ", "1.2,", "1.2.3.4", "one", ">1.2", "^", "1.2-1.4", "1.2 -", "1.2 - x", "== 1.2", "*, 1", "1.2.3+0"]:
        asserts.true(env, parse_version_spec(spec).error != None, "`{}` should be invalid".format(spec))
        asserts.equals(env, None, parse_version_spec(spec).ranges)

    return unittest.end(env)

_wildcard_test = unittest.make(_wildcard_test_impl)
_caret_test = unittest.make(_caret_test_impl)
_tilde_test = unittest.make(_tilde_test_impl)
_equality_and_inequality_test = unittest.make(_equality_and_inequality_test_impl)
_hyphen_and_union_test = unittest.make(_hyphen_and_union_test_impl)
_versions_test = unittest.make(_versions_test_impl)
_invalid_test = unittest.make(_invalid_test_impl)

def version_spec_test_suite(name):
    """Define the test suite.

    Args:
        name (str): The name of the test suite.
    """
    unittest.suite(
        name,
        _wildcard_test,
        _caret_test,
        _tilde_test,
        _equality_and_inequality_test,
        _hyphen_and_union_test,
        _versions_test,
        _invalid_test,
    )
