# Estrutura inicial do banco

O banco `LojaVirtual` começa com cinco tabelas no schema `dbo`.

| Tabela | Conteúdo e integridade |
| --- | --- |
| `Clientes` | Nome, e-mail único, cidade, estado e data de cadastro. |
| `Categorias` | Nome único para agrupar produtos. |
| `Produtos` | Categoria, nome, preço decimal, estoque não negativo e indicador de atividade. |
| `Pedidos` | Cliente, data, status controlado e total não negativo. |
| `ItensPedido` | Produto, pedido, quantidade positiva e preço unitário histórico. |

## Relacionamentos

- `Produtos.CategoriaID` → `Categorias.CategoriaID`;
- `Pedidos.ClienteID` → `Clientes.ClienteID`;
- `ItensPedido.PedidoID` → `Pedidos.PedidoID`;
- `ItensPedido.ProdutoID` → `Produtos.ProdutoID`.

Os valores monetários usam `DECIMAL`; o preço guardado no item não muda quando o preço atual do produto é alterado. O Roteiro 4 acrescentou `AuditoriaPrecos`, que conserva preço anterior/novo, data e usuário do banco para alterações reais de preço. O Roteiro 5 acrescentou `Pagamentos`, com um pagamento por pedido e valor positivo. O Roteiro 6 acrescentou `AlertasEstoque`, que referencia produtos e classifica alertas como `URGENTE` ou `ATENCAO`. O Roteiro 7 acrescentou o índice `IX_Pedidos_Cliente_Data` para consultas por cliente e período. O Roteiro 8 acrescentou `vw_CatalogoPublico`, a role `rl_CatalogoLeitura`, o usuário contido `usr_CatalogoTeste` e a busca parametrizada.
