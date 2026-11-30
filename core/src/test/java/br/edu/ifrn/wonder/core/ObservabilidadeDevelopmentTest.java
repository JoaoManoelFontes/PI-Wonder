package br.edu.ifrn.wonder.core;

import io.micrometer.prometheusmetrics.PrometheusMeterRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.ApplicationContext;
import org.springframework.test.context.ActiveProfiles;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;

import static org.assertj.core.api.Assertions.assertThat;

@ActiveProfiles("development")
@SpringBootTest(classes = ObservabilidadeProductionTest.Aplicacao.class,
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class ObservabilidadeDevelopmentTest {
    @LocalServerPort
    int porta;

    @Autowired
    ApplicationContext contexto;

    @Test
    void desenvolvimentoNaoDisponibilizaPrometheus() throws Exception {
        assertThat(contexto.getBeansOfType(PrometheusMeterRegistry.class)).isEmpty();
        var pedido = HttpRequest.newBuilder(URI.create("http://localhost:" + porta + "/actuator/prometheus"))
                .header("Authorization", "Bearer teste").build();
        var resposta = HttpClient.newHttpClient().send(pedido, HttpResponse.BodyHandlers.ofString());
        assertThat(resposta.statusCode()).isEqualTo(404);
    }
}
