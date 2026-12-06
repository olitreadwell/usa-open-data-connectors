"""Offline tests for every adapter in the US Python port."""

from __future__ import annotations

import re
from pathlib import Path
from typing import Any

import pytest

from usadata import US_DATA_SOURCES, get_us_data_source
from usadata.errors import UsSourceParseError

REPO_ROOT = Path(__file__).resolve().parents[2]
TYPESCRIPT_SOURCES = REPO_ROOT / "packages" / "usa-sources" / "src"
TYPESCRIPT_REGISTRY = TYPESCRIPT_SOURCES / "registry.ts"


def typescript_registry_ids() -> list[str]:
    """Reads the adapter ids from the TypeScript registry, in registry order."""
    text = TYPESCRIPT_REGISTRY.read_text(encoding="utf-8")
    imports = dict(re.findall(r"import \{ (\w+) \} from '\./([\w]+)\.js';", text))
    body = re.search(r"export const US_DATA_SOURCES[^=]*=\s*\[(.*?)\n\];", text, re.DOTALL)
    assert body is not None
    ids: list[str] = []
    for adapter_name in re.findall(r"^\s*(\w+Adapter),", body.group(1), re.MULTILINE):
        module = imports[adapter_name]
        source = (TYPESCRIPT_SOURCES / f"{module}.ts").read_text(encoding="utf-8")
        declaration = re.search(rf"export const {adapter_name}\b", source)
        assert declaration is not None
        tail = source[declaration.start() :]
        field = re.search(r"\bid:\s*([A-Z][A-Z0-9_]+|'[^']+')", tail) or re.search(
            r"\bsourceId:\s*([A-Z][A-Z0-9_]+|'[^']+')", tail
        )
        assert field is not None
        expression = field.group(1)
        if expression.startswith("'"):
            ids.append(expression.strip("'"))
            continue
        constant = re.search(rf"export const {expression}\s*=\s*'([^']+)'", source)
        assert constant is not None
        ids.append(constant.group(1))
    return ids


EXPECTED_FIXTURE_VALUES = {
    "bls-unemployment-rate": ("points", 247),
    "usgs-hawaii-earthquakes": ("count", 264),
    "cdc-county-obesity": ("countyCount", 2956),
    "ncei-annual-temperature": ("yearCount", 131),
    "noaa-sea-level": ("yearCount", 155),
    "treasury-avg-interest-rate": ("monthCount", 308),
    "fema-disaster-declarations": ("declarationCount", 5272),
    "openfda-food-recalls": ("recallCount", 29463),
    "usgs-peak-streamflow": ("yearCount", 165),
    "cpsc-product-recalls": ("totalRecalls", 3986),
    "cfpb-consumer-complaints": ("totalComplaints", 18145013),
    "treasury-debt-to-penny": ("dayCount", 10),
    "sec-edgar-filings": ("filingCount", 1001),
    "fdic-bank-directory": ("bankCount", 10),
    "clinicaltrials-studies": ("studyCount", 10),
    "nws-point-forecast": ("gridId", "LWX"),
    "usaspending-agencies": ("agencyCount", 111),
    "epa-envirofacts-facilities": ("facilityCount", 10),
    "ncbi-pubmed-search": ("returnedCount", 10),
    "nih-reporter-projects": ("projectCount", 10),
    "cdc-socrata-catalogue": ("entryCount", 10),
    "healthdata-socrata-catalogue": ("entryCount", 10),
    "nyc-open-data-catalogue": ("entryCount", 50),
    "bts-transportation-stats": ("entryCount", 10),
    "estimatetax-income-tax": ("taxYear", 2026),
    "callook-callsigns": ("callsignCount", 10),
    "college-scorecard-institutions": ("institutionCount", 6),
    "publicdatahub-hospital-quality": ("measureCount", 7),
    "nextbus-transit-vehicles": ("vehicleCount", 5),
    "federal-register-documents": ("documentCount", 10),
    "nhtsa-vehicle-models": ("modelCount", 50),
    "fcc-socrata-catalogue": ("entryCount", 10),
    "ny-state-open-data-catalogue": ("entryCount", 10),
    "chicago-open-data-catalogue": ("entryCount", 10),
    "seattle-open-data-catalogue": ("entryCount", 10),
    "texas-open-data-catalogue": ("entryCount", 10),
    "colorado-open-data-catalogue": ("entryCount", 10),
    "washington-state-open-data-catalogue": ("entryCount", 10),
    "michigan-open-data-catalogue": ("entryCount", 10),
    "oregon-open-data-catalogue": ("entryCount", 10),
    "pennsylvania-open-data-catalogue": ("entryCount", 10),
    "illinois-open-data-catalogue": ("entryCount", 10),
    "new-jersey-open-data-catalogue": ("entryCount", 10),
    "vermont-open-data-catalogue": ("entryCount", 10),
    "los-angeles-open-data-catalogue": ("entryCount", 10),
    "san-francisco-open-data-catalogue": ("entryCount", 10),
    "california-open-data-catalogue": ("entryCount", 10),
}


def test_registry_matches_typescript_adapter_ids() -> None:
    assert [source.id for source in US_DATA_SOURCES] == typescript_registry_ids()


def test_registry_lookup_and_metadata() -> None:
    assert get_us_data_source("bls-unemployment-rate") is not None
    assert get_us_data_source("does-not-exist") is None
    for source in US_DATA_SOURCES:
        assert source.name
        assert source.auth == "none"
        assert source.description


@pytest.mark.parametrize("source", US_DATA_SOURCES, ids=lambda source: source.id)
def test_every_adapter_has_a_parser_fixture_and_fetcher(source: Any) -> None:
    assert callable(source.parse)
    assert callable(source.fetch_live)
    with pytest.raises(UsSourceParseError):
        source.parse(None)


@pytest.mark.parametrize("source", US_DATA_SOURCES, ids=lambda source: source.id)
def test_every_adapter_parses_its_committed_fixture(source: Any) -> None:
    parsed = source.load_fixture()
    assert isinstance(parsed, dict)
    key, expected = EXPECTED_FIXTURE_VALUES[source.id]
    actual = parsed[key]
    assert (len(actual) if isinstance(actual, list) else actual) == expected
