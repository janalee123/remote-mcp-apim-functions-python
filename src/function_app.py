from dataclasses import dataclass
import json
import logging
from datetime import datetime

import azure.functions as func

# Configure logging to ensure it goes to Application Insights
logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

app = func.FunctionApp(http_auth_level=func.AuthLevel.FUNCTION)

# Constants for the Azure Blob Storage container, file, and blob path
_SNIPPET_NAME_PROPERTY_NAME = "snippetname"
_SNIPPET_PROPERTY_NAME = "snippet"
_BLOB_PATH = "snippets/{mcptoolargs." + _SNIPPET_NAME_PROPERTY_NAME + "}.json"


@dataclass
class ToolProperty:
    propertyName: str
    propertyType: str
    description: str


# Define the tool properties using the ToolProperty class
tool_properties_save_snippets_object = [
    ToolProperty(_SNIPPET_NAME_PROPERTY_NAME, "string", "The name of the snippet."),
    ToolProperty(_SNIPPET_PROPERTY_NAME, "string", "The content of the snippet."),
]

tool_properties_get_snippets_object = [ToolProperty(_SNIPPET_NAME_PROPERTY_NAME, "string", "The name of the snippet.")]

# Convert the tool properties to JSON
tool_properties_save_snippets_json = json.dumps([prop.__dict__ for prop in tool_properties_save_snippets_object])
tool_properties_get_snippets_json = json.dumps([prop.__dict__ for prop in tool_properties_get_snippets_object])


@app.generic_trigger(
    arg_name="context",
    type="mcpToolTrigger",
    toolName="hello_mcp",
    description="Hello world.",
    toolProperties="[]",
)
def hello_mcp(context) -> str:
    """
    A simple function that returns a greeting message.

    Args:
        context: The trigger context (not used in this function).

    Returns:
        str: A greeting message.
    """
    logger.info("=== MCP TOOL INVOKED: hello_mcp ===")
    logger.info(f"Timestamp: {datetime.utcnow().isoformat()}")
    logger.info(f"Context: {context}")
    result = "Hello I am MCPTool!"
    logger.info(f"Result: {result}")
    logger.info("=== MCP TOOL COMPLETED: hello_mcp ===")
    return result


@app.generic_trigger(
    arg_name="context",
    type="mcpToolTrigger",
    toolName="get_snippet",
    description="Retrieve a snippet by name.",
    toolProperties=tool_properties_get_snippets_json,
)
@app.generic_input_binding(arg_name="file", type="blob", connection="AzureWebJobsStorage", path=_BLOB_PATH)
def get_snippet(file: func.InputStream, context) -> str:
    """
    Retrieves a snippet by name from Azure Blob Storage.

    Args:
        file (func.InputStream): The input binding to read the snippet from Azure Blob Storage.
        context: The trigger context containing the input arguments.

    Returns:
        str: The content of the snippet or an error message.
    """
    logger.info("=== MCP TOOL INVOKED: get_snippet ===")
    logger.info(f"Timestamp: {datetime.utcnow().isoformat()}")
    logger.info(f"Context: {context}")
    snippet_content = file.read().decode("utf-8")
    logger.info(f"Retrieved snippet content: {snippet_content}")
    logger.info("=== MCP TOOL COMPLETED: get_snippet ===")
    return snippet_content


@app.generic_trigger(
    arg_name="context",
    type="mcpToolTrigger",
    toolName="save_snippet",
    description="Save a snippet with a name.",
    toolProperties=tool_properties_save_snippets_json,
)
@app.generic_output_binding(arg_name="file", type="blob", connection="AzureWebJobsStorage", path=_BLOB_PATH)
def save_snippet(file: func.Out[str], context) -> str:
    logger.info("=== MCP TOOL INVOKED: save_snippet ===")
    logger.info(f"Timestamp: {datetime.utcnow().isoformat()}")
    logger.info(f"Context: {context}")
    
    content = json.loads(context)
    if "arguments" not in content:
        logger.warning("No arguments provided")
        return "No arguments provided"

    snippet_name_from_args = content["arguments"].get(_SNIPPET_NAME_PROPERTY_NAME)
    snippet_content_from_args = content["arguments"].get(_SNIPPET_PROPERTY_NAME)

    if not snippet_name_from_args:
        logger.warning("No snippet name provided")
        return "No snippet name provided"

    if not snippet_content_from_args:
        logger.warning("No snippet content provided")
        return "No snippet content provided"

    file.set(snippet_content_from_args)
    logger.info(f"Saved snippet: name={snippet_name_from_args}, content={snippet_content_from_args}")
    logger.info("=== MCP TOOL COMPLETED: save_snippet ===")
    return f"Snippet '{snippet_content_from_args}' saved successfully"
