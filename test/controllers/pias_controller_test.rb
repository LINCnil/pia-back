require 'test_helper'
require_dependency 'pias_controller'

class PiasControllerTest < ActionDispatch::IntegrationTest
  ApplicationController.include(Pundit::Authorization)

  setup do
    @pia = FactoryBot.create(:pia)
  end

  test 'should get index' do
    get pias_url, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should create pia' do
    assert_difference('Pia.count') do
      post pias_url, params: { pia: { name: 'PIA' } }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 201
  end

  test 'should show pia' do
    get pia_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should update pia' do
    patch pia_url(@pia), params: { pia: {} }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response 200
  end

  test 'should destroy pia' do
    assert_difference('Pia.count', -1) do
      delete pia_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'should duplicate pia' do
    assert_difference('Pia.count') do
      post duplicate_pia_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }
    end
  end

  test 'returns the example pia and exports its associations' do
    @pia.update!(is_example: 1)
    answer = FactoryBot.create(:answer, pia: @pia)

    get example_pias_url, params: { export: true }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_response :success
    assert_equal @pia.id, response.parsed_body['id']
    assert_includes response.parsed_body['answers'].map { |entry| entry['id'] }, answer.id
  end

  test 'handles an absent example' do
    get example_pias_url, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_response :success
    assert_equal 'null', response.body
  end

  test 'rejects invalid creation and update' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_no_difference('Pia.count') { post pias_url, params: { pia: { name: '' } }, headers: headers, as: :json }
    assert_response :unprocessable_entity
    assert response.parsed_body.key?('name')

    patch pia_url(@pia), params: { pia: { name: '' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_not_empty @pia.reload.name
  end

  test 'reports conflicting updates with the latest record' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    old_version = @pia.lock_version
    @pia.update!(name: 'Current version')

    patch pia_url(@pia), params: { pia: { name: 'Stale version', lock_version: old_version } }, headers: headers, as: :json

    assert_response :conflict
    assert_equal 'pia', response.parsed_body.dig('errors', 'model')
    assert_equal 'Current version', response.parsed_body.dig('errors', 'record', 'name')
    assert_equal 'update', response.parsed_body.dig('errors', 'attempted_action')
  end

  test 'imports a JSON file' do
    data = [{ name: 'Imported PIA', answers: [], comments: [], evaluations: [], measures: [] }]
    Tempfile.create(['pia-import', '.json']) do |file|
      file.write(data.to_json)
      file.flush

      assert_difference('Pia.count', 1) do
        post import_pias_url, params: { import: { data: Rack::Test::UploadedFile.new(file.path, 'application/json') } },
                              headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }
      end
    end
    assert_response :no_content
    assert Pia.exists?(name: 'Imported PIA')
  end

  test 'manages associated users and free text names when authentication is enabled' do
    author = FactoryBot.create(:user, firstname: 'Alice', lastname: 'Smith')
    unnamed = FactoryBot.create(:user, firstname: '', lastname: '')
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    attributes = {
      name: 'Authenticated PIA',
      structure_data: '{"sections":[]}',
      authors: "#{author.id},#{author.id},External",
      evaluators: unnamed.id.to_s,
      validators: author.id.to_s,
      guests: unnamed.id.to_s
    }

    with_env('ENABLE_AUTHENTICATION' => 'true') do
      post pias_url, params: { pia: attributes }, headers: headers, as: :json
      assert_response :created
      pia = Pia.find(response.parsed_body['id'])
      assert_equal 'Alice Smith,Alice Smith,External', pia.author_name
      assert_equal unnamed.email, pia.evaluator_name
      assert_equal 'Alice Smith', pia.validator_name
      assert_equal({ 'sections' => [] }, pia.structure_data)
      assert_equal 4, pia.user_pias.count

      patch pia_url(pia), params: { pia: { authors: 'Replacement', evaluators: '', validators: '', guests: '' } },
                          headers: headers, as: :json
      assert_response :success
      assert_equal 'Replacement', pia.reload.author_name
      assert_empty pia.user_pias
    end
  end

  test 'limits authenticated nontechnical users to their associated pias' do
    user = FactoryBot.create(:user, is_technical_admin: false, is_functional_admin: false)
    FactoryBot.create(:user_pia, pia: @pia, user: user)
    other = FactoryBot.create(:pia)
    application = Doorkeeper::Application.find_or_create_by!(name: 'PIA', redirect_uri: 'urn:ietf:wg:oauth:2.0:oob', scopes: %w[read write])
    token = Doorkeeper::AccessToken.create!(application: application, resource_owner_id: user.id)

    with_env('ENABLE_AUTHENTICATION' => 'true') do
      get pias_url, params: { sort: { column: 'name', direction: 'invalid' } },
                    headers: { 'Authorization' => "Bearer #{token.token}" }
    end

    assert_response :success
    ids = response.parsed_body.map { |pia| pia['id'] }
    assert_includes ids, @pia.id
    assert_not_includes ids, other.id
  end

  test 'enforces the pia policy when authentication is enabled' do
    user = FactoryBot.create(:user, is_technical_admin: false, is_functional_admin: false)
    application = Doorkeeper::Application.find_or_create_by!(name: 'PIA', redirect_uri: 'urn:ietf:wg:oauth:2.0:oob', scopes: %w[read write])
    token = Doorkeeper::AccessToken.create!(application: application, resource_owner_id: user.id)
    callback_present = PiasController._process_action_callbacks.any? { |callback| callback.filter == :authorize_pia }
    PiasController.set_callback(:process_action, :before, :authorize_pia) unless callback_present

    with_env('ENABLE_AUTHENTICATION' => 'true') do
      assert_raises(Pundit::NotAuthorizedError) do
        get pia_url(@pia), headers: { 'Authorization' => "Bearer #{token.token}" }
      end
      FactoryBot.create(:user_pia, pia: @pia, user: user)
      get pia_url(@pia), headers: { 'Authorization' => "Bearer #{token.token}" }
      assert_response :success
    end
  ensure
    PiasController.skip_callback(:process_action, :before, :authorize_pia) unless callback_present
  end
end
