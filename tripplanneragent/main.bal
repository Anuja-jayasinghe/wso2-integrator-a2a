import ballerina/a2a;
import ballerina/ai;
import ballerina/io;
import ballerinax/ai.anthropic;
import wso2/a2a_toolkit;

// This whole file is what an "A2A Service" low-code tile would generate:
// an ai:Agent, an a2a:Listener with its Agent Card, and one service
// declaration whose body is a single call to a2a_toolkit:runAgent --
// exactly the shape agents.bal's own AI Chat Agent service already has
// (one call to assistantAgent.run), confirmed to compile and serve real
// requests as a plain declaration before this was written (see
// a2a-ai-toolkit's agent_service.bal header).

configurable string anthropicApiKey = ?;
configurable int agentPort = 9096;

final anthropic:ModelProvider claudeModel = check new (anthropicApiKey, anthropic:CLAUDE_HAIKU_4_5);

final ai:Agent tripPlanner = check new (
    systemPrompt = {
        role: "Trip Planner",
        instructions: string `If the user's message does not name a specific destination city, set status
to "input_required" and message to a short question asking which city.
Otherwise set status to "completed" and message to a short, concrete
one-day itinerary for that city -- 3 to 4 activities, each one sentence.
Never answer in any other format, and never ask more than one clarifying
question before producing an itinerary once a destination is known.`
    },
    model = claudeModel
);

listener a2a:Listener tripPlannerListener = new (agentPort, agentCard = {
    name: "Trip Planner Agent",
    description: "A Claude-backed agent that plans short, one-day trip itineraries",
    version: "1.0.0",
    skills: [
        {
            id: "plan-day-trip",
            name: "Plan a Day Trip",
            description: "Plans a short, one-day itinerary for a named destination city",
            tags: ["travel", "itinerary"],
            examples: ["Plan me a day trip to Paris", "What should I do in Kyoto for a day?"]
        }
    ],
    defaultInputModes: ["text"],
    defaultOutputModes: ["text"],
    capabilities: {},
    supportedInterfaces: []
});

isolated service a2a:Service on tripPlannerListener {
    isolated remote function onMessage(a2a:RequestContext context, a2a:TaskUpdater updater)
            returns a2a:Message|a2a:Error? {
        return a2a_toolkit:runAgent(tripPlanner, context, updater, inputRequired = true);
    }
}

public function main() {
    io:println(string `Trip Planner Agent (Claude-backed) listening on http://localhost:${agentPort}`);
}
