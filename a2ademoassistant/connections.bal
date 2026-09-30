import ballerinax/ai.anthropic;
import wso2/a2a_toolkit;

// The WSO2 default provider's bundled token (Config.toml's
// ballerina.ai.wso2ProviderConfig.accessToken) is expired, so this demo
// runs on a real model instead: Claude Haiku 4.5, via the same
// anthropicApiKey configurable pattern a2a-library-testing-plan's demo
// servers already use.
configurable string anthropicApiKey = ?;
final anthropic:ModelProvider claudeModel = check new (anthropicApiKey, anthropic:CLAUDE_HAIKU_4_5);

final AiMcpbasetoolkit aiMcpbasetoolkit = check new ("https://mcp.context7.com/mcp");

// Replaces functions.bal/functionsOld.bal's hand-rolled discoverAgentTool/
// delegateToAgentTool/getTaskStatusTool/cancelTaskTool -- one line here
// instead of ~250 lines of JSON-RPC glue against an a2a:JsonRpcClient the
// current ballerina/a2a (HTTP+JSON only) doesn't even have anymore.
final a2a_toolkit:A2aToolKit a2aAgents = check new (agents = [
    {agent: "http://localhost:10000"},
    {agent: "http://localhost:11000"}
]);
