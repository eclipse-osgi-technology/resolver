/*******************************************************************************
 * Copyright (c) 2026 Contributors to the Eclipse Foundation.
 *
 * This program and the accompanying materials are made
 * available under the terms of the Eclipse Public License 2.0
 * which is available at https://www.eclipse.org/legal/epl-2.0/
 *
 * SPDX-License-Identifier: EPL-2.0
 *******************************************************************************/
/*
 * Specification mode: derives the candidates of a requirement (the `matches` of the resolver model) from names and versions.
 * The scenarios do not need it, there the candidates are given by the resolve context.
 * It is used to explore the rules without a fixed input, and to cross check the candidates of the resolve context
 * against the rules of the specification for the scenarios that only use names and version ranges.
 * Attributes, filters and directives such as mandatory are not part of it.
 */
module matching

open resource
open versions

abstract sig Name {}

one sig Versioning {
    capVersion    : Capability -> lone Version, // the version of the exported package
    reqRange      : Requirement -> lone Range, // no range matches every version
    bundleName    : Bundle -> one Name,
    bundleVersion : Bundle -> one Version,
    reqName       : Requirement -> lone Name // the symbolic name of a Require-Bundle requirement
}

// an export satisfies an import if the package is the same and the version is in the range
fun importMatches[i : Requirement] : set Capability {
    { e : PackageCaps | e.pkg = i.pkg and
        (no Versioning.reqRange[i] or includes[Versioning.reqRange[i], Versioning.capVersion[e]]) }
}

// the bundle capability of a bundle satisfies a requirement if the symbolic name is the same and the bundle version is in the range
fun requireMatches[q : Requirement] : set Capability {
    { c : BundleCaps | Versioning.bundleName[provider[c]] = Versioning.reqName[q] and
        (no Versioning.reqRange[q] or includes[Versioning.reqRange[q], Versioning.bundleVersion[provider[c]]]) }
}

pred matchesFromVersions {
    all e : PackageCaps | one Versioning.capVersion[e]
    all i : PackageReqs | i.matches = importMatches[i]
    all q : BundleReqs | q.matches = requireMatches[q]
}
