# frozen_string_literal: true

require_relative 'spec_helper'

class SourcesSpec < Minitest::Test
  REPO_ROOT = File.expand_path('../..', __dir__)
  TYPESCRIPT_SOURCES = File.join(REPO_ROOT, 'packages', 'usa-sources', 'src')
  TYPESCRIPT_REGISTRY = File.join(TYPESCRIPT_SOURCES, 'registry.ts')

  def typescript_registry_ids
    text = File.read(TYPESCRIPT_REGISTRY, encoding: 'UTF-8')
    imports = text.scan(/import \{ (\w+) \} from '\.\/(\w+)\.js';/).to_h
    body = text.match(/export const US_DATA_SOURCES[^=]*=\s*\[(.*?)\n\];/m)
    raise 'TypeScript registry array not found' if body.nil?

    body[1].scan(/^\s*(\w+Adapter),/).flatten.map do |adapter_name|
      typescript_adapter_id(adapter_name, imports.fetch(adapter_name))
    end
  end

  def typescript_adapter_id(adapter_name, module_name)
    source = File.read(File.join(TYPESCRIPT_SOURCES, "#{module_name}.ts"), encoding: 'UTF-8')
    declaration = source.index("export const #{adapter_name}")
    raise "Adapter declaration not found: #{adapter_name}" if declaration.nil?

    expression = adapter_id_expression(source[declaration..])[1]
    return expression[1..-2] if expression.start_with?("'")

    constant = source.match(/export const #{expression}\s*=\s*'([^']+)'/)
    raise "Adapter id constant not found: #{expression}" if constant.nil?

    constant[1]
  end

  def adapter_id_expression(tail)
    tail.match(/\bid:\s*([A-Z][A-Z0-9_]+|'[^']+')/) ||
      tail.match(/\bsourceId:\s*([A-Z][A-Z0-9_]+|'[^']+')/) ||
      raise('Adapter id not found')
  end

  EXPECTED_FIXTURE_VALUES = {
    'bls-unemployment-rate' => ['points', 247],
    'usgs-hawaii-earthquakes' => ['count', 264],
    'cdc-county-obesity' => ['countyCount', 2956],
    'ncei-annual-temperature' => ['yearCount', 131],
    'noaa-sea-level' => ['yearCount', 155],
    'treasury-avg-interest-rate' => ['monthCount', 308],
    'fema-disaster-declarations' => ['declarationCount', 5272],
    'openfda-food-recalls' => ['recallCount', 29_463],
    'usgs-peak-streamflow' => ['yearCount', 165],
    'cpsc-product-recalls' => ['totalRecalls', 3986],
    'cfpb-consumer-complaints' => ['totalComplaints', 18_145_013],
    'treasury-debt-to-penny' => ['dayCount', 10],
    'sec-edgar-filings' => ['filingCount', 1001],
    'fdic-bank-directory' => ['bankCount', 10],
    'clinicaltrials-studies' => ['studyCount', 10],
    'nws-point-forecast' => ['gridId', 'LWX'],
    'usaspending-agencies' => ['agencyCount', 111],
    'epa-envirofacts-facilities' => ['facilityCount', 10],
    'ncbi-pubmed-search' => ['returnedCount', 10],
    'nih-reporter-projects' => ['projectCount', 10],
    'cdc-socrata-catalogue' => ['entryCount', 10],
    'healthdata-socrata-catalogue' => ['entryCount', 10],
    'nyc-open-data-catalogue' => ['entryCount', 50],
    'bts-transportation-stats' => ['entryCount', 10],
    'estimatetax-income-tax' => ['taxYear', 2026],
    'callook-callsigns' => ['callsignCount', 10],
    'college-scorecard-institutions' => ['institutionCount', 6],
    'publicdatahub-hospital-quality' => ['measureCount', 7],
    'nextbus-transit-vehicles' => ['vehicleCount', 5],
    'federal-register-documents' => ['documentCount', 10],
    'nhtsa-vehicle-models' => ['modelCount', 50],
    'fcc-socrata-catalogue' => ['entryCount', 10],
    'ny-state-open-data-catalogue' => ['entryCount', 10],
    'chicago-open-data-catalogue' => ['entryCount', 10],
    'seattle-open-data-catalogue' => ['entryCount', 10],
    'texas-open-data-catalogue' => ['entryCount', 10],
    'colorado-open-data-catalogue' => ['entryCount', 10],
    'washington-state-open-data-catalogue' => ['entryCount', 10],
    'michigan-open-data-catalogue' => ['entryCount', 10],
    'oregon-open-data-catalogue' => ['entryCount', 10],
    'pennsylvania-open-data-catalogue' => ['entryCount', 10],
    'illinois-open-data-catalogue' => ['entryCount', 10],
    'new-jersey-open-data-catalogue' => ['entryCount', 10],
    'vermont-open-data-catalogue' => ['entryCount', 10],
    'los-angeles-open-data-catalogue' => ['entryCount', 10],
    'san-francisco-open-data-catalogue' => ['entryCount', 10],
    'california-open-data-catalogue' => ['entryCount', 10]
  }.freeze

  def test_registry_matches_typescript_adapter_ids
    assert_equal typescript_registry_ids, Usadata::US_DATA_SOURCES.map(&:id)
  end

  def test_registry_lookup_and_metadata
    refute_nil Usadata.get_us_data_source('bls-unemployment-rate')
    assert_nil Usadata.get_us_data_source('does-not-exist')
    Usadata::US_DATA_SOURCES.each do |source|
      refute_empty source.name
      assert_equal 'none', source.auth
      refute_empty source.description
    end
  end

  EXPECTED_FIXTURE_VALUES.each do |source_id, (key, expected)|
    define_method("test_#{source_id.tr('-', '_')}_parses_its_committed_fixture") do
      source = Usadata.get_us_data_source(source_id)
      refute_nil source, source_id
      parsed = source.load_fixture.call
      actual = parsed.fetch(key)
      assert_equal(expected, actual.is_a?(Array) ? actual.length : actual, source_id)
      assert_respond_to source.fetch_live, :call
      assert_raises(Usadata::UsSourceParseError) { source.parse.call(nil) }
    end
  end
end
