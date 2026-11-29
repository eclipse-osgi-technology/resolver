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
 * Resolver model: the wires of a candidate resolution that satisfy the requirements of the resources in resource.als.
 * The class space rules (substitution, uses, visibility) are in module_layer.als.
 *
 * The scenario files generated from the Cucumber features open this module,
 * declare their bundles, exports and imports as `one sig`s and ask whether a valid resolution exists.
 * The rules are numbered R1.. in the comments below.
 */
module resolver

open resource

/*
 * One candidate outcome of a resolve.
 * `wire` maps a requirement to the capabilities that satisfy it, a wire to a package capability of the own bundle is a self wire (the export is kept).
 */
sig Resolution {
    resolved    : set Bundle,
    wire        : Requirement -> set Capability,
    substituted : set Capability // defined by module_layer.als
} {
    // R1 only resolved bundles have wires
    wire.Capability in resolved.needs
    // R2 a requirement is wired to matching capabilities of resolved bundles, a substituted export is not available
    all q : Requirement, c : q.wire | c in q.matches and provider[c] in resolved and c not in substituted
    // R3 a mandatory requirement of a resolved bundle needs a wire
    all b : resolved, q : b.needs | q in MandatoryRequirement implies some q.wire
    // R4 a requirement is wired to one capability, with multiple cardinality to every available one
    all q : Requirement - Multiple | lone q.wire
    all q : (resolved.needs & Multiple) | q.wire = (q.matches & resolved.provides) - substituted
}

pred mandatoryResolved[r : Resolution, m : set Bundle] { m in r.resolved }
