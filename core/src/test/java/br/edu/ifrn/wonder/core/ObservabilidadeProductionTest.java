package br.edu.ifrn.wonder.core;

import br.edu.ifrn.wonder.core.security.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.EnableAutoConfiguration;
import org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration;
import org.springframework.boot.amqp.autoconfigure.RabbitAutoConfiguration;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.DefaultOAuth2AuthenticatedPrincipal;
import org.springframework.security.oauth2.server.resource.introspection.OpaqueTokenIntrospector;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;

@ActiveProfiles("production")
@SpringBootTest(classes = ObservabilidadeProductionTest.Aplicacao.class,
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {"spring.application.name=core", "management.server.port=0", "KEYCLOAK_JWK_SET_URI=http://localhost/jwks",
                "KEYCLOAK_ISSUER_URI=http://localhost/realms/teste"})
class ObservabilidadeProductionTest {
    @LocalServerPort
    int portaApi;

    @Value("${local.management.port}")
    int portaGerenciamento;

    private final HttpClient cliente = HttpClient.newHttpClient();
    private static final AtomicInteger introspeccoes = new AtomicInteger();

    @Test
    void coletaInternaExpõeMetricasEHistogramasSemLiberarApi() throws Exception {
        assertThat(consultar(portaApi, "/protegido", false).statusCode()).isEqualTo(401);
        int consultasAnteriores = introspeccoes.get();
        assertThat(consultar(portaApi, "/protegido", true).statusCode()).isEqualTo(200);
        assertThat(introspeccoes.get()).isGreaterThan(consultasAnteriores);

        var metricas = consultar(portaGerenciamento, "/actuator/prometheus", false);
        assertThat(metricas.statusCode()).isEqualTo(200);
        assertThat(metricas.body()).contains("jvm_memory_used_bytes", "process_uptime_seconds",
                "application=\"core\"", "http_server_requests_seconds_bucket", "le=\"");
        assertThat(consultar(portaGerenciamento, "/actuator/health", false).body())
                .contains("\"status\":\"UP\"").doesNotContain("components", "details");

        assertThat(consultar(portaApi, "/actuator/prometheus", false).statusCode()).isEqualTo(401);
        assertThat(consultar(portaApi, "/actuator/prometheus", true).statusCode()).isEqualTo(404);
        for (String caminho : List.of("/actuator/env", "/actuator/configprops", "/actuator/heapdump", "/actuator/info")) {
            assertThat(consultar(portaGerenciamento, caminho, true).statusCode()).isEqualTo(404);
        }
    }

    private HttpResponse<String> consultar(int porta, String caminho, boolean autenticado) throws Exception {
        var pedido = HttpRequest.newBuilder(URI.create("http://localhost:" + porta + caminho));
        if (autenticado) {
            pedido.header("Authorization", "Bearer teste");
        }
        return cliente.send(pedido.build(), HttpResponse.BodyHandlers.ofString());
    }

    @Configuration(proxyBeanMethods = false)
    @EnableAutoConfiguration(exclude = {DataSourceAutoConfiguration.class, RabbitAutoConfiguration.class})
    @Import({SecurityConfig.class, RotaProtegida.class})
    static class Aplicacao {
        @Bean
        OpaqueTokenIntrospector introspector() {
            return token -> {
                introspeccoes.incrementAndGet();
                return new DefaultOAuth2AuthenticatedPrincipal("usuario", Map.of("sub", "usuario"),
                        List.of(new SimpleGrantedAuthority("ROLE_CUSTOMER")));
            };
        }
    }

    @RestController
    static class RotaProtegida {
        @GetMapping("/protegido")
        String consultar() {
            return "ok";
        }
    }
}
