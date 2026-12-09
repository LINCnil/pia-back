require 'test_helper'

class StructuresControllerTest < ActionDispatch::IntegrationTest
  setup do
    @structure = FactoryBot.create(:structure)
  end

  test 'should get index' do
    get structures_url, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should create structure' do
    structure_build = FactoryBot.build(:structure)
    assert_difference('Structure.count') do
      post structures_url,
           params: { structure: { name: 'Structure 1', sector_name: 'Structure Sector Name 1', data: '{"sections":[]}' } },
           headers: { 'Authorization' => "Bearer #{doorkeeper_token}" },
           as: :json
    end

    assert_response 201
  end

  test 'should show structure' do
    get structure_url(@structure), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should update structure' do
    patch structure_url(@structure), params: { structure: { name: 'Structure 1 updated' } }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response 200
  end

  test 'should destroy structure' do
    assert_difference('Structure.count', -1) do
      delete structure_url(@structure), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'accepts a sorting column and parses updated structure data' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    get structures_url, params: { sort: { column: 'name', direction: 'invalid' } }, headers: headers
    assert_response :success

    patch structure_url(@structure), params: { structure: { data: '{"sections":[1]}' } }, headers: headers, as: :json
    assert_response :success
    assert_equal({ 'sections' => [1] }, @structure.reload.data)
  end

  test 'returns validation errors when structure saves are aborted' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    callback = -> { errors.add(:base, 'Save rejected'); throw :abort }
    Structure.set_callback(:save, :before, callback)

    post structures_url, params: { structure: { name: 'Rejected', sector_name: 'Sector', data: '{}' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_includes response.parsed_body['base'], 'Save rejected'

    patch structure_url(@structure), params: { structure: { name: 'Rejected' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_includes response.parsed_body['base'], 'Save rejected'
    assert_not_equal 'Rejected', @structure.reload.name
  ensure
    Structure.skip_callback(:save, :before, callback)
  end

  test 'permits only data in import parameters' do
    controller = StructuresController.new
    controller.params = ActionController::Parameters.new(import: { data: 'payload', unexpected: 'ignored' })

    assert_equal({ 'data' => 'payload' }, controller.send(:import_params).to_h)
  end
end
