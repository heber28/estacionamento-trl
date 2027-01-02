import java.io.PrintStream;
import java.sql.*;

// Lê mensalistas, veículos e o último uso e pagamento de cada um do Oracle 8.1.7, em transação somente leitura, e
// escreve na saída padrão uma linha por registro, com campos separados por US (0x1F).
public class ExportarMensalistas {
  static final String SEP = "\u001f";

  static void export(Connection c, PrintStream out, String kind, String sql) throws SQLException {
    Statement st = c.createStatement();
    st.setQueryTimeout(90);
    ResultSet r = st.executeQuery(sql);
    int n = r.getMetaData().getColumnCount();
    while (r.next()) {
      StringBuilder line = new StringBuilder(kind);
      for (int i = 1; i <= n; i++) {
        String v = r.getString(i);
        line.append(SEP).append(v == null ? "" : v.replaceAll("[\\x00-\\x1f]", " "));
      }
      out.print(line.append('\n'));
    }
    r.close();
    st.close();
  }

  public static void main(String[] args) throws Exception {
    Class.forName("oracle.jdbc.driver.OracleDriver");
    Connection c = DriverManager.getConnection(
        System.getenv("ORACLE_URL"), System.getenv("ORACLE_USER"), System.getenv("ORACLE_PASSWORD"));
    c.setAutoCommit(false);
    Statement s = c.createStatement();
    s.execute("SET TRANSACTION READ ONLY");
    s.close();
    PrintStream out = new PrintStream(System.out, false, "UTF-8");
    export(c, out, "M", "select id_mensalista, tipo, ativo, flg_bloqueado, nome, num_cpf, telefone, fone_celular, "
        + "to_char(vencimento, 'YYYY-MM-DD') from trl_mensalista order by id_mensalista");
    export(c, out, "V", "select id_veiculo, id_mensalista, placa, modelo from trl_veiculo_mensalista order by id_veiculo");
    // Último uso e último pagamento de mensalidade (fluxo M) nos últimos 400 dias, em uma só leitura.
    export(c, out, "U", "select id_mensalista, to_char(max(dt_operacao), 'YYYY-MM-DD'), "
        + "max(decode(fluxo, 'M', decode(sign(valor_pago), 1, to_char(dt_operacao, 'YYYYMMDD') "
        + "|| lpad(id_estacionamento, 12, '0') || '|' || to_char(valor_pago, 'FM99990.00')))) "
        + "from trl_estacionamento where dt_operacao >= trunc(sysdate) - 400 and id_mensalista is not null "
        + "group by id_mensalista");
    out.println("FIM");
    out.flush();
    c.rollback();
    c.close();
  }
}
