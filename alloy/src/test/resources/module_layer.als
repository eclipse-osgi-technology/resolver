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
 * Class space rules of the OSGi Core module layer: substitution, visibility of Require-Bundle and uses constraints.
 * The scenario files generated from the Cucumber features open resolver and module-layer,
 * declare their bundles, exports and imports as `one sig`s and ask whether a valid resolution exists.
 */
module module_layer

open resolver

// R5 an export is substituted when an import of the same package of its bundle is wired to another bundle
fact substitution {
    all r : Resolution | r.substituted = { e : PackageCaps | provider[e] in r.resolved and
        some i : importsOf[provider[e]], x : i.(r.wire) | i.pkg = e.pkg and provider[x] != provider[e] }
}

// R6 the exports a bundle gets from its imports, wires to the own bundle (a kept export) included
fun imported[r : Resolution, b : Bundle, p : Pkg] : set Capability {
    { e : PackageCaps | some i : importsOf[b] | i.pkg = p and e in i.(r.wire) }
}

// R7 what requirers of the bundles cs get from them, a substituted export is replaced by the export the bundle imported instead
fun provided[r : Resolution, cs : set Bundle] : Pkg -> Capability {
    { p : Pkg, e : PackageCaps | some c : cs, x : exportsOf[c] | c in r.resolved and x.pkg = p and
        ((x not in r.substituted and e = x) or (x in r.substituted and e in imported[r, c, p])) }
}

// reexport passes the required bundles of a bundle on to its requirers
fun reexp[r : Resolution] : Bundle -> Bundle {
    { c, d : Bundle | d in provider[(requiresOf[c] & Reexported).(r.wire)] }
}

// the bundles whose exports a bundle sees through its requirements
fun space[r : Resolution, b : Bundle] : set Bundle {
    provider[requiresOf[b].(r.wire)] + provider[requiresOf[b].(r.wire)].^(reexp[r])
}

// R8 what the bundle sees of a package: imports first, then required bundles, then the own export if kept
fun view[r : Resolution, b : Bundle] : Pkg -> Capability {
    { p : Pkg, e : PackageCaps | b in r.resolved and (
        (some imported[r, b, p]) => e in imported[r, b, p]
        else (some p.(provided[r, space[r, b]])) => e in p.(provided[r, space[r, b]])
        else (e in exportsOf[b] and e.pkg = p and e not in r.substituted)) }
}

// R9 uses: capability x is implied by capability s if the bundle of s sees the package that s uses from x
fun implied[r : Resolution] : Capability -> Capability {
    { s : Capability, x : PackageCaps | some p : s.uses | x in view[r, provider[s]][p] }
}

// a bundle sees every used package of what it sees or is wired to from the provider that the capability sees,
// a package split over required bundles has several
pred usesConsistent[r : Resolution] {
    all b : r.resolved, s : view[r, b][Pkg] + b.needs.(r.wire), x : s.^(implied[r]) |
        (some view[r, b][x.pkg]) implies x in view[r, b][x.pkg]
}

pred valid[r : Resolution, m : set Bundle] { mandatoryResolved[r, m] and usesConsistent[r] }

// same without the uses constraint, used to tell a uses failure from a missing provider
pred validIgnoringUses[r : Resolution, m : set Bundle] { mandatoryResolved[r, m] }
