package br.edu.ifrn.wonder.core.security;

import static org.assertj.core.api.Assertions.*;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.DefaultOAuth2AuthenticatedPrincipal;
import org.springframework.security.oauth2.server.resource.introspection.BadOpaqueTokenException;

class SecurityConfigTests {
    private static final String ISSUER = "https://auth.wonder.test/realms/wonder";

    @Test
    void deveRecusarIssuerAusenteOuDivergenteNaIntrospeccao() {
        for (Map<String, Object> atributos : List.<Map<String, Object>>of(
                Map.of("sub", UUID.randomUUID().toString()),
                Map.of("sub", UUID.randomUUID().toString(), "iss", "https://outro.test/realms/wonder"))) {
            var introspector = new KeycloakTokenIntrospector(token ->
                    new DefaultOAuth2AuthenticatedPrincipal(atributos, List.of()), ISSUER);
            assertThatThrownBy(() -> introspector.introspect("token"))
                    .isInstanceOf(BadOpaqueTokenException.class).hasMessage("Emissor do token inválido");
        }
    }

    @Test
    void devePropagarIndisponibilidadeSemAutenticarPorOutroCaminho() {
        var falha = new org.springframework.security.oauth2.server.resource.introspection.OAuth2IntrospectionException(
                "Keycloak indisponível");
        var introspector = new KeycloakTokenIntrospector(token -> { throw falha; }, ISSUER);
        assertThatThrownBy(() -> introspector.introspect("token")).isSameAs(falha);
    }
    @Test
    void devePreservarScopesEMapearRolesDoKeycloakSemCache() {
        String id = UUID.randomUUID().toString();
        AtomicInteger chamadas = new AtomicInteger();
        var introspector = new KeycloakTokenIntrospector(token -> {
            chamadas.incrementAndGet();
            return new DefaultOAuth2AuthenticatedPrincipal(Map.of("iss", ISSUER, "sub", id,
                    "realm_access", Map.of("roles", List.of("CUSTOMER", "PROVIDER", "ADMIN", 42))),
                    List.of(new SimpleGrantedAuthority("SCOPE_email")));
        }, ISSUER);
        var principal = introspector.introspect("token");
        introspector.introspect("token");
        assertThat(chamadas.get()).isEqualTo(2);
        assertThat(principal.getName()).isEqualTo(id);
        assertThat(principal.getAuthorities()).extracting(GrantedAuthority::getAuthority)
                .containsExactly("SCOPE_email", "ROLE_CUSTOMER", "ROLE_PROVIDER", "ROLE_ADMIN");
    }

    @Test
    void deveRecusarTokenInativoESubInvalidoSemConcederAcesso() {
        var inativo = new KeycloakTokenIntrospector(token -> { throw new BadOpaqueTokenException("inactive"); }, ISSUER);
        assertThatThrownBy(() -> inativo.introspect("token")).isInstanceOf(BadOpaqueTokenException.class);
        var invalido = new KeycloakTokenIntrospector(token ->
                new DefaultOAuth2AuthenticatedPrincipal(Map.of("iss", ISSUER, "sub", "inválido"), List.of()), ISSUER);
        assertThatThrownBy(() -> invalido.introspect("token")).isInstanceOf(BadOpaqueTokenException.class);
    }

    @Test
    void deveIgnorarRolesAusentesOuMalformadas() {
        for (Object acesso : List.of(Map.of(), Map.of("roles", "ADMIN"), "ADMIN")) {
            var introspector = new KeycloakTokenIntrospector(token -> new DefaultOAuth2AuthenticatedPrincipal(
                    Map.of("iss", ISSUER, "sub", UUID.randomUUID().toString(), "realm_access", acesso), List.of()), ISSUER);
            assertThat(introspector.introspect("token").getAuthorities()).isEmpty();
        }
    }
}
