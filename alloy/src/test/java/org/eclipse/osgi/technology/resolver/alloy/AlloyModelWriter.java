/*******************************************************************************
 * Copyright (c) 2026 Contributors to the Eclipse Foundation.
 *
 * This program and the accompanying materials are made
 * available under the terms of the Eclipse Public License 2.0
 * which is available at https://www.eclipse.org/legal/epl-2.0/
 *
 * SPDX-License-Identifier: EPL-2.0
 *******************************************************************************/
package org.eclipse.osgi.technology.resolver.alloy;

import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Writes the scenario of an {@link AlloyWorld} as an Alloy module that opens
 * {@code resolver.als} and {@code module_layer.als}.
 */
class AlloyModelWriter {

    private static final String SCOPE = " for exactly 1 Resolution, 0 Pkg, 0 Bundle, 0 Namespace, 0 Capability,"
            + " 0 Requirement, 0 MandatoryRequirement, 0 OptionalRequirement\n";

    static String write(AlloyWorld world, String title) {
        Matching matching = new Matching(world);
        StringBuilder sb = new StringBuilder();
        sb.append("// Generated for: ").append(title).append("\n");
        world.descriptions.forEach(d -> sb.append("//   ").append(d).append('\n'));
        sb.append("open resolver\nopen module_layer\n\n");

        List<String> pkgs = new ArrayList<>();
        for (BundleSpec b : world.bundles) {
            for (ExportSpec e : b.exports) {
                pkgs.add(e.pkg());
                pkgs.addAll(e.uses());
            }
            imports(matching, b).forEach(i -> pkgs.add(i.pkg()));
        }
        world.bundles.forEach(b -> b.provides.forEach(c -> pkgs.addAll(c.uses())));
        pkgs.stream().distinct().forEach(p -> sb.append("one sig ").append(AlloyWorld.pkg(p)).append(" extends Pkg {}\n"));
        Stream.concat(world.bundles.stream().flatMap(b -> needs(matching, b).stream()).map(NeedSpec::ns),
                world.bundles.stream().flatMap(b -> b.provides.stream()).map(CapabilitySpec::ns)).distinct()
                .forEach(n -> sb.append("one sig ").append(AlloyWorld.ns(n)).append(" extends Namespace {}\n"));
        for (BundleSpec b : world.bundles) {
            sb.append("one sig ").append(b.atom).append(" extends Bundle {}\n");
            sb.append("one sig ").append(Matching.bundleCapability(b)).append(" extends Capability {}\n");
            b.exports.forEach(e -> sb.append("one sig ").append(e.atom()).append(" extends Capability {}\n"));
            b.provides.forEach(c -> sb.append("one sig ").append(c.atom()).append(" extends Capability {}\n"));
            imports(matching, b).forEach(i -> sb.append("one sig ").append(i.atom()).append(" extends ")
                    .append(i.optional() ? "OptionalRequirement" : "MandatoryRequirement").append(" {}\n"));
            b.requires.forEach(q -> sb.append("one sig ").append(q.atom()).append(" extends ")
                    .append(q.optional() ? "OptionalRequirement" : "MandatoryRequirement").append(" {}\n"));
            needs(matching, b).forEach(q -> sb.append("one sig ").append(q.atom()).append(" extends ")
                    .append(q.optional() ? "OptionalRequirement" : "MandatoryRequirement").append(" {}\n"));
        }

        sb.append("\nfact {\n");
        for (BundleSpec b : world.bundles) {
            List<String> provides = new ArrayList<>();
            provides.add(Matching.bundleCapability(b));
            b.exports.forEach(e -> provides.add(e.atom()));
            b.provides.forEach(c -> provides.add(c.atom()));
            List<String> needs = new ArrayList<>();
            imports(matching, b).forEach(i -> needs.add(i.atom()));
            b.requires.forEach(q -> needs.add(q.atom()));
            needs(matching, b).forEach(q -> needs.add(q.atom()));
            sb.append("    ").append(set(b.atom + ".provides", provides)).append('\n');
            sb.append("    ").append(set(b.atom + ".needs", needs)).append('\n');
            sb.append("    ").append(Matching.bundleCapability(b)).append(".ns = BundleNs\n");
            sb.append("    no ").append(Matching.bundleCapability(b)).append(".uses\n");
            for (CapabilitySpec c : b.provides) {
                sb.append("    ").append(c.atom()).append(".ns = ").append(AlloyWorld.ns(c.ns())).append('\n');
                sb.append("    ").append(set(c.atom() + ".uses", c.uses().stream().map(AlloyWorld::pkg).toList()))
                        .append('\n');
            }
            for (NeedSpec q : needs(matching, b)) {
                sb.append("    ").append(q.atom()).append(".ns = ").append(AlloyWorld.ns(q.ns())).append('\n');
                sb.append("    ").append(set(q.atom() + ".matches", matching.matches(matching.requirement(q))))
                        .append('\n');
            }
            for (RequireSpec q : b.requires) {
                sb.append("    ").append(q.atom()).append(".ns = BundleNs\n");
                sb.append("    ").append(set(q.atom() + ".matches", matching.matches(matching.requirement(q))))
                        .append('\n');
            }
            for (ExportSpec e : b.exports) {
                sb.append("    ").append(e.atom()).append(".ns = PackageNs\n");
                sb.append("    ").append(e.atom()).append(".pkg = ").append(AlloyWorld.pkg(e.pkg())).append('\n');
                sb.append("    ").append(set(e.atom() + ".uses", e.uses().stream().map(AlloyWorld::pkg).toList()))
                        .append('\n');
            }
            for (ImportSpec i : imports(matching, b)) {
                sb.append("    ").append(i.atom()).append(".ns = PackageNs\n");
                sb.append("    ").append(i.atom()).append(".pkg = ").append(AlloyWorld.pkg(i.pkg())).append('\n');
                sb.append("    ").append(set(i.atom() + ".matches", matching.matches(matching.requirement(i))))
                        .append('\n');
            }
        }
        List<String> reexported = world.bundles.stream().flatMap(b -> b.requires.stream())
                .filter(RequireSpec::reexport).map(RequireSpec::atom).toList();
        sb.append("    ").append(reexported.isEmpty() ? "no Reexported" : "Reexported = " + String.join(" + ", reexported))
                .append('\n');
        List<String> multiple = world.bundles.stream().flatMap(b -> needs(matching, b).stream())
                .filter(NeedSpec::multiple).map(NeedSpec::atom).toList();
        sb.append("    ").append(multiple.isEmpty() ? "no Multiple" : "Multiple = " + String.join(" + ", multiple))
                .append('\n');
        sb.append("}\n\n");

        String m = world.mandatory.isEmpty() ? "none"
                : world.mandatory.stream().map(b -> b.atom).collect(Collectors.joining(" + "));
        String asserted = world.assertions.stream().map(a -> " and (" + a + ")").collect(Collectors.joining());
        sb.append("run satisfiable { some r : Resolution | valid[r, ").append(m).append("]").append(asserted)
                .append(" }").append(SCOPE);
        sb.append("run validResolution { some r : Resolution | valid[r, ").append(m).append("] }").append(SCOPE);
        sb.append("run withoutUses { some r : Resolution | validIgnoringUses[r, ").append(m).append("] }")
                .append(SCOPE);
        return sb.toString();
    }

    // generic requirements that are not effective at resolve time are ignored by a resolver
    private static List<NeedSpec> needs(Matching m, BundleSpec b) {
        return b.needs.stream().filter(m::effective).toList();
    }

    // imports that are not effective at resolve time are ignored by a resolver
    private static List<ImportSpec> imports(Matching m, BundleSpec b) {
        return b.imports.stream().filter(m::effective).toList();
    }

    private static String set(String lhs, List<String> atoms) {
        return atoms.isEmpty() ? "no " + lhs : lhs + " = " + String.join(" + ", atoms);
    }
}
