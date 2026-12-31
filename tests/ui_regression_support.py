"""Shared assertions, AST-like helpers, and file paths for test_ui_*.py modules."""

from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "scripts/lib"))
from qml_surfaces import Surface

__all__ = [
    "Surface",
    "root",
    "general_qml",
    "providers_qml",
    "diagnostics_qml",
    "config_xml",
    "provider_accounts_panel_qml",
    "provider_header_qml",
    "provider_config_row_qml",
    "provider_usage_row_qml",
    "overview_provider_row_qml",
    "provider_detail_section_qml",
    "provider_cost_section_qml",
    "compact_representation_qml",
    "global_tab_qml",
    "interactive_chart_qml",
    "sessions_view_qml",
    "session_labels_qml",
    "copyable_value_qml",
    "spend_view_qml",
    "full_representation_qml",
    "cost_trust_notice_qml",
    "plain_tool_tip_qml",
    "code_contains",
    "function_body",
    "id_block",
    "qml_default_literal",
    "assert_form_sections",
    "assert_dismissible_message_restores_visibility",
    "enclosing_element",
    "require_block_fragment",
]

general_qml = root / "contents/ui/configGeneral.qml"
providers_qml = root / "contents/ui/configProviders.qml"
diagnostics_qml = root / "contents/ui/configDiagnostics.qml"
config_xml = root / "contents/config/main.xml"
provider_accounts_panel_qml = root / "contents/ui/components/ProviderAccountsPanel.qml"
provider_header_qml = root / "contents/ui/components/ProviderHeader.qml"
provider_config_row_qml = root / "contents/ui/components/ProviderConfigRow.qml"
provider_usage_row_qml = root / "contents/ui/components/ProviderUsageRow.qml"
overview_provider_row_qml = root / "contents/ui/components/OverviewProviderRow.qml"
provider_detail_section_qml = root / "contents/ui/components/ProviderDetailSection.qml"
provider_cost_section_qml = root / "contents/ui/components/ProviderCostSection.qml"
compact_representation_qml = root / "contents/ui/components/CompactRepresentation.qml"
global_tab_qml = root / "contents/ui/components/GlobalTab.qml"
interactive_chart_qml = root / "contents/ui/components/InteractiveChart.qml"
sessions_view_qml = root / "contents/ui/components/SessionsView.qml"
session_labels_qml = root / "contents/ui/components/SessionLabels.qml"
copyable_value_qml = root / "contents/ui/components/CopyableValue.qml"
spend_view_qml = root / "contents/ui/components/SpendView.qml"
full_representation_qml = root / "contents/ui/components/FullRepresentation.qml"
cost_trust_notice_qml = root / "contents/ui/components/CostTrustNotice.qml"
plain_tool_tip_qml = root / "contents/ui/components/PlainToolTip.qml"


def code_contains(block, fragment):
    """Substring match that ignores the spacing qmlformat chooses.

    `qmlformat` writes anonymous functions as `function (args)`, breaks a
    one-line body across lines, and terminates statements with `;`. Matching the
    literal spelling would turn a pure reformat into a failing check while the
    behavior is untouched, which is the defect these assertions exist to catch
    elsewhere. Only layout is normalized: the statement sequence, the
    identifiers, and the operators all still have to match, so a real edit fails.
    """
    def squeeze(value):
        # qmlformat only changes layout outside quoted strings.
        parts = re.split(r"""(//[^\n]*|"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|`(?:[^`\\]|\\.)*`)""", value)
        for index in range(0, len(parts), 2):
            code = parts[index].replace("function (", "function(").replace(";", " ")
            parts[index] = re.sub(r"\s+", " ", code).replace("( ", "(").replace(" )", ")")
        return "".join(parts)
    return squeeze(fragment) in squeeze(block)


def function_body(text, name):
    marker = f"function {name}("
    start = text.find(marker)
    if start < 0:
        raise AssertionError(f"missing function {name}")
    return Surface._match_braces(text, text.index("{", start))


def _enclosing_brace(text, position):
    depth = 0
    for index in range(position - 1, -1, -1):
        if text[index] == "}":
            depth += 1
        elif text[index] == "{":
            if depth == 0:
                return index
            depth -= 1
    raise AssertionError("missing enclosing object")


def id_block(text, object_id):
    match = re.search(rf"\bid:\s*{re.escape(object_id)}\b", text)
    if not match:
        raise AssertionError(f"missing id {object_id}")
    return Surface._match_braces(text, _enclosing_brace(text, match.start()))


def qml_default_literal(entry_type, value):
    if entry_type == "String":
        return '"' + value + '"'
    if entry_type == "Bool":
        return "true" if value == "true" else "false"
    return str(int(value))


def assert_form_sections(text, filename, labels):
    for label in labels:
        pattern = re.compile(
            r"Kirigami\.Separator\s*\{[^}]*"
            + re.escape(f'Kirigami.FormData.label: i18n("{label}")')
            + r"[^}]*Kirigami\.FormData\.isSection:\s*true",
            re.S,
        )
        if not pattern.search(text):
            raise AssertionError(
                f"{filename} must expose a FormLayout section labelled {label!r}"
            )


def assert_dismissible_message_restores_visibility(surface, object_id, state_property):
    block = surface.id_block(object_id)
    for fragment in (
        f"if (visible || !parent || !parent.visible || {state_property}.length === 0)",
        f'{state_property} = ""',
        f"visible = Qt.binding(function() {{ return {state_property}.length > 0 }})",
    ):
        if not code_contains(block, fragment):
            raise AssertionError(
                f"dismissible message {object_id!r} must clear only on close and restore "
                f"its visibility binding; missing {fragment!r}"
            )


def enclosing_element(source_lines, index):
    text = "\n".join(source_lines[:index])
    brace = _enclosing_brace(text, len(text))
    opener = re.search(r"\b([A-Z][\w.]*)\s*$", text[:brace])
    return opener.group(1) if opener else ""


def require_block_fragment(file, block_id, needle):
    content = Path(file).read_text(encoding="utf-8")
    match = re.search(rf"\b{re.escape(block_id)}(?!\w)", content)
    if not match or needle not in Surface._match_braces(content, _enclosing_brace(content, match.start())):
        rel = Path(file).relative_to(root)
        raise AssertionError(f"missing expected UI fragment in {block_id} in {rel}: {needle}")
