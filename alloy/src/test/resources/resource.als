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
 * Resources of the OSGi requirement and capability model: bundles that provide capabilities and have requirements,
 * both of a namespace. Packages (exports and imports) and Require-Bundle are capabilities and requirements
 * of the namespaces osgi.wiring.package and osgi.wiring.bundle, every other namespace has no dedicated rules.
 * Which wires a resolve creates is defined in resolver.als.
 */
module resource

abstract sig Pkg {}

abstract sig Namespace {}

one sig PackageNs, BundleNs extends Namespace {} // osgi.wiring.package and osgi.wiring.bundle

abstract sig Bundle {
    provides : set Capability,
    needs    : set Requirement
}

abstract sig Capability {
    ns   : one Namespace,
    pkg  : lone Pkg, // the exported package of a capability of osgi.wiring.package
    uses : set Pkg
}

abstract sig Requirement {
    ns      : one Namespace,
    pkg     : lone Pkg, // the imported package of a requirement of osgi.wiring.package
    matches : set Capability // capabilities of the namespace that satisfy the filter, precomputed by the generator
}

abstract sig OptionalRequirement extends Requirement {}
abstract sig MandatoryRequirement extends Requirement {}

// requirements with cardinality:=multiple, they are wired to every available provider
sig Multiple in Requirement {}

// requirements with visibility:=reexport (Require-Bundle), a subset because it is orthogonal to optional
sig Reexported in Requirement {}

// a capability or requirement belongs to one bundle, a bundle has at most one capability of osgi.wiring.bundle
// a package is only named in the namespace osgi.wiring.package
fact structure {
    all c : Capability | lone provides.c
    all q : Requirement | lone needs.q
    all c : Capability | (c.ns = PackageNs) iff one c.pkg
    all q : Requirement | (q.ns = PackageNs) iff one q.pkg
    all b : Bundle | lone b.provides & BundleCaps
    // cardinality:=multiple is not available for imports, reexport only for Require-Bundle
    no Multiple & PackageReqs
    Reexported in BundleReqs
}

fun PackageCaps : set Capability { { c : Capability | c.ns = PackageNs } }
fun BundleCaps : set Capability { { c : Capability | c.ns = BundleNs } }
fun PackageReqs : set Requirement { { q : Requirement | q.ns = PackageNs } }
fun BundleReqs : set Requirement { { q : Requirement | q.ns = BundleNs } }

// the exports of a bundle
fun exportsOf[b : Bundle] : set Capability { b.provides & PackageCaps }

// the imports of a bundle
fun importsOf[b : Bundle] : set Requirement { b.needs & PackageReqs }

// the Require-Bundle requirements of a bundle
fun requiresOf[b : Bundle] : set Requirement { b.needs & BundleReqs }

// the bundles that provide capabilities
fun provider[c : set Capability] : set Bundle { provides.c }

// a bundle that is valid by the specification does not import the same package twice
pred wellFormed {
    all b : Bundle, disj i, j : importsOf[b] | i.pkg != j.pkg
}
