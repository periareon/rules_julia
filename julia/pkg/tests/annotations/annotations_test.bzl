"""Unit tests for merging `pkg_annotation` tags by package version."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//julia/pkg/private:pkg.bzl", "merge_annotations")
load("//julia/pkg/private:version_spec.bzl", "parse_version_spec")

def _annotation(dep, version, data):
    return struct(
        dep = dep,
        version = version,
        ranges = parse_version_spec(version).ranges,
        data = data,
    )

def _patch(name):
    return {"patches": [name]}

def _match_test_impl(ctx):
    env = unittest.begin(ctx)

    # `*` applies to every version, even one a lockfile does not record.
    any = [_annotation("Foo", "*", _patch("any"))]
    asserts.equals(env, _patch("any"), merge_annotations(any, "Foo", "1.2.3"))
    asserts.equals(env, _patch("any"), merge_annotations(any, "Foo", "9.0.0"))
    asserts.equals(env, _patch("any"), merge_annotations(any, "Foo", ""))

    # A specifier applies only to the versions it matches.
    tilde = [_annotation("Foo", "~1.2", _patch("tilde"))]
    asserts.equals(env, _patch("tilde"), merge_annotations(tilde, "Foo", "1.2.3"))
    asserts.equals(env, None, merge_annotations(tilde, "Foo", "1.3.0"))

    # The version as written matches only itself, even when it is not a specifier.
    exact = [_annotation("Foo", "1.2.3+0", _patch("exact"))]
    asserts.equals(env, None, parse_version_spec("1.2.3+0").ranges)
    asserts.equals(env, _patch("exact"), merge_annotations(exact, "Foo", "1.2.3+0"))
    asserts.equals(env, None, merge_annotations(exact, "Foo", "1.2.3"))
    asserts.equals(env, None, merge_annotations(exact, "Foo", "1.2.3+1"))

    # A wildcard `dep` applies to every package.
    every = [_annotation("*", "*", {"patch_tool": "gpatch"})]
    asserts.equals(env, {"patch_tool": "gpatch"}, merge_annotations(every, "Foo", "1.2.3"))
    asserts.equals(env, {"patch_tool": "gpatch"}, merge_annotations(every, "Bar", "0.1.0"))

    # Other packages are unaffected.
    asserts.equals(env, None, merge_annotations(any + tilde + exact, "Bar", "1.2.3"))
    asserts.equals(env, None, merge_annotations([], "Foo", "1.2.3"))

    return unittest.end(env)

def _merge_test_impl(ctx):
    env = unittest.begin(ctx)

    annotations = [
        _annotation("*", "*", {"patch_tool": "gpatch"}),
        _annotation("Foo", "*", {"patch_args": ["-p1"], "patches": ["any.patch", "shared.patch"]}),
        _annotation("Foo", "1", {"patch_args": ["-p1"], "patch_tool": "patch", "patches": ["one.patch", "shared.patch"]}),
        _annotation("Foo", "2", {"patches": ["two.patch"]}),
    ]

    # Everything matching is applied in declaration order: `patches` and
    # `patch_args` concatenate and the last `patch_tool` wins.
    asserts.equals(
        env,
        {
            "patch_args": ["-p1", "-p1"],
            "patch_tool": "patch",
            "patches": ["any.patch", "shared.patch", "one.patch"],
        },
        merge_annotations(annotations, "Foo", "1.2.3"),
    )
    asserts.equals(
        env,
        {
            "patch_args": ["-p1"],
            "patch_tool": "gpatch",
            "patches": ["any.patch", "shared.patch", "two.patch"],
        },
        merge_annotations(annotations, "Foo", "2.0.0"),
    )
    asserts.equals(
        env,
        {
            "patch_args": ["-p1"],
            "patch_tool": "gpatch",
            "patches": ["any.patch", "shared.patch"],
        },
        merge_annotations(annotations, "Foo", "3.0.0"),
    )

    return unittest.end(env)

_match_test = unittest.make(_match_test_impl)
_merge_test = unittest.make(_merge_test_impl)

def annotations_test_suite(name):
    """Define the test suite.

    Args:
        name (str): The name of the test suite.
    """
    unittest.suite(name, _match_test, _merge_test)
