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
 * Resources of the OSGi requirement and capability model: bundles with exports, imports and requires,
 * and generic capabilities and requirements of namespaces.
 * Which wires a resolve creates is defined in resolver.als.
 */
module resource

abstract sig Pkg {}

abstract sig Bundle {
    exports  : set Export,
    imports  : set Import,
    requires : set Require,
    provides : set Capability, // capabilities of namespaces that have no dedicated rules, e.g. osgi.contract or custom ones
    needs    : set Requirement
}

abstract sig Export {
    pkg  : one Pkg,
    uses : set Pkg
}

abstract sig Import {
    pkg     : one Pkg,
    matches : set Export // exports that satisfy package name, version range and attributes, precomputed by the generator
}

abstract sig OptionalImport extends Import {}
abstract sig MandatoryImport extends Import {}

abstract sig Require {
    matches : set Bundle // bundles that satisfy symbolic name and version range, precomputed by the generator
}

abstract sig OptionalRequire extends Require {}
abstract sig MandatoryRequire extends Require {}

abstract sig Namespace {}

abstract sig Capability {
    uses : set Pkg
}

abstract sig Requirement {
    ns      : one Namespace,
    matches : set Capability // capabilities of the namespace that satisfy the filter, precomputed by the generator
}

abstract sig OptionalRequirement extends Requirement {}
abstract sig MandatoryRequirement extends Requirement {}

// requirements with cardinality:=multiple, they are wired to every available provider
sig Multiple in Requirement {}

// requirements with visibility:=reexport, a subset because it is orthogonal to optional
sig Reexported in Require {}

// an export, import or requirement belongs to one bundle
fact oneOwner {
    all e : Export | lone exports.e
    all i : Import | lone imports.i
    all q : Require | lone requires.q
    all q : Requirement | lone needs.q
    all c : Capability | lone provides.c
}

// the exporting bundle of an export
fun owner[e : Export] : Bundle { exports.e }

// the importing bundle of an import
fun importer[i : Import] : Bundle { imports.i }

// a bundle that is valid by the specification does not import the same package twice
pred wellFormed {
    all b : Bundle, disj i, j : b.imports | i.pkg != j.pkg
}
