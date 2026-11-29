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
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;

import org.eclipse.osgi.technology.resolver.testsuite.DefaultResolveContext;
import org.osgi.framework.namespace.BundleNamespace;
import org.osgi.framework.namespace.HostNamespace;
import org.osgi.framework.namespace.IdentityNamespace;
import org.osgi.framework.namespace.PackageNamespace;
import org.osgi.resource.Capability;
import org.osgi.resource.Requirement;
import org.osgi.resource.Resource;

/**
 * Builds the resources of a scenario and relates their capabilities and
 * requirements to the atoms of the Alloy model. Which capability satisfies a
 * requirement is decided by the same resolve context as in the other
 * resolvers, the Alloy model only decides which of them are wired.
 */
class Matching {

    final DefaultResolveContext context;
    final Map<Capability, String> capabilities = new IdentityHashMap<>();
    private final Map<ImportSpec, Requirement> imports = new IdentityHashMap<>();
    private final Map<RequireSpec, Requirement> requires = new IdentityHashMap<>();
    private final Map<NeedSpec, Requirement> needs = new IdentityHashMap<>();

    Matching(AlloyWorld world) {
        List<Resource> available = new ArrayList<>();
        for (BundleSpec b : world.bundles) {
            Resource resource = b.builder.build();
            available.add(resource);
            // the builder adds one capability or requirement per step, in the order of the steps
            relate(b.exports, resource.getCapabilities(PackageNamespace.PACKAGE_NAMESPACE), (e, c) -> capabilities.put(c, e.atom()));
            relate(b.imports, resource.getRequirements(PackageNamespace.PACKAGE_NAMESPACE), imports::put);
            relate(b.provides, resource.getCapabilities(null).stream().filter(c -> generic(c.getNamespace())).toList(),
                    (s, c) -> capabilities.put(c, s.atom()));
            relate(b.needs, resource.getRequirements(null).stream().filter(q -> generic(q.getNamespace())).toList(),
                    needs::put);
            relate(b.requires, resource.getRequirements(BundleNamespace.BUNDLE_NAMESPACE), requires::put);
            List<Capability> bundleCapabilities = resource.getCapabilities(BundleNamespace.BUNDLE_NAMESPACE);
            if (bundleCapabilities.size() > 1) {
                throw new IllegalStateException(b.atom + " has several bundle capabilities");
            }
            bundleCapabilities.forEach(c -> capabilities.put(c, bundleCapability(b)));
        }
        context = new DefaultResolveContext(available, List.of(), List.of());
    }

    private static <S, T> void relate(List<S> specs, List<T> built, java.util.function.BiConsumer<S, T> into) {
        if (specs.size() != built.size()) {
            throw new IllegalStateException("The resource has " + built.size() + " entries for " + specs.size() + " steps");
        }
        for (int i = 0; i < specs.size(); i++) {
            into.accept(specs.get(i), built.get(i));
        }
    }

    /** The name of the atom of the capability of the namespace osgi.wiring.bundle of a bundle. */
    static String bundleCapability(BundleSpec b) {
        return "bc_" + b.atom;
    }

    /** The atoms of the capabilities that satisfy a requirement, found like a resolver asks its resolve context. */
    List<String> matches(Requirement requirement) {
        List<String> matches = new ArrayList<>();
        for (Capability c : context.findProviders(requirement)) {
            matches.add(capabilities.get(c));
        }
        return matches;
    }

    Requirement requirement(ImportSpec i) {
        return imports.get(i);
    }

    // the namespaces that have dedicated rules in the model
    private static boolean generic(String namespace) {
        return !List.of(PackageNamespace.PACKAGE_NAMESPACE, BundleNamespace.BUNDLE_NAMESPACE,
                HostNamespace.HOST_NAMESPACE, IdentityNamespace.IDENTITY_NAMESPACE).contains(namespace);
    }

    Requirement requirement(NeedSpec q) {
        return needs.get(q);
    }

    boolean effective(NeedSpec q) {
        return context.isEffective(needs.get(q));
    }

    Requirement requirement(RequireSpec q) {
        return requires.get(q);
    }

    /** Whether the requirement is effective at resolve time, others are not part of the model. */
    boolean effective(ImportSpec i) {
        return context.isEffective(imports.get(i));
    }
}
