package br.edu.ifrn.wonder.notification;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.boot.web.server.context.WebServerApplicationContext;
import io.micrometer.prometheusmetrics.PrometheusMeterRegistry;

import static org.assertj.core.api.Assertions.assertThat;

@Import(TestcontainersConfiguration.class)
@ActiveProfiles("development")
@SpringBootTest
class NotificationApplicationTests {

	@Autowired
	ApplicationContext contexto;

	@Test
	void contextLoads() {
		assertThat(contexto).isNotInstanceOf(WebServerApplicationContext.class);
		assertThat(contexto.getEnvironment().getProperty("spring.main.web-application-type")).isEqualTo("none");
		assertThat(contexto.getBeansOfType(PrometheusMeterRegistry.class)).isEmpty();
	}

}
