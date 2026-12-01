package br.edu.ifrn.wonder.notification.service;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Locale;

import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;
import org.springframework.util.Assert;

import br.edu.ifrn.wonder.notification.dto.EmailRequest;
import br.edu.ifrn.wonder.notification.dto.ExportacaoConcluida;

@Component
public class ExportacaoConcluidaTemplate {

    private static final DateTimeFormatter FORMATO_VALIDADE = DateTimeFormatter
            .ofPattern("dd/MM/yyyy HH:mm").withZone(ZoneId.of("America/Sao_Paulo"));

    private final String modeloTexto;
    private final String modeloHtml;

    public ExportacaoConcluidaTemplate() throws IOException {
        modeloTexto = new ClassPathResource("templates/exportacao_concluida.txt")
                .getContentAsString(StandardCharsets.UTF_8);
        modeloHtml = new ClassPathResource("templates/exportacao_concluida.html")
                .getContentAsString(StandardCharsets.UTF_8);
    }

    public EmailRequest renderizar(ExportacaoConcluida exportacao) {
        Assert.notNull(exportacao, "A exportação é obrigatória");
        Assert.notNull(exportacao.exportacaoId(), "O identificador da exportação é obrigatório");
        Assert.hasText(exportacao.email(), "O destinatário é obrigatório");
        Assert.hasText(exportacao.nome(), "O nome é obrigatório");
        Assert.hasText(exportacao.nomeArquivo(), "O nome do arquivo é obrigatório");
        Assert.hasText(exportacao.arquivoUrl(), "O link de download é obrigatório");
        Assert.notNull(exportacao.expiraEm(), "A validade do link é obrigatória");

        var validade = FORMATO_VALIDADE.format(exportacao.expiraEm());
        var descricao = descricaoExportacao(exportacao.tipo());
        var texto = modeloTexto.formatted(exportacao.nome(), exportacao.nomeArquivo(), exportacao.arquivoUrl(), validade);
        var html = modeloHtml
                .replace("{{NOME}}", escaparHtml(exportacao.nome()))
                .replace("{{DESCRICAO_EXPORTACAO}}", escaparHtml(descricao))
                .replace("{{NOME_ARQUIVO}}", escaparHtml(exportacao.nomeArquivo()))
                .replace("{{ARQUIVO_URL}}", escaparHtml(exportacao.arquivoUrl()))
                .replace("{{VALIDADE}}", escaparHtml(validade));

        return new EmailRequest(exportacao.email(), "Exportação concluída com sucesso no Wonder", texto, html);
    }

    private String descricaoExportacao(String tipo) {
        if (tipo == null) {
            return "Exportação de dados";
        }

        return switch (tipo.strip().toUpperCase(Locale.ROOT)) {
            case "AGENDAMENTOS" -> "Exportação de agendamentos";
            case "USUARIOS" -> "Exportação de usuários";
            case "PRESTADORES" -> "Exportação de prestadores";
            default -> "Exportação de dados";
        };
    }

    private String escaparHtml(String valor) {
        return valor.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&#39;");
    }
}
