require 'test_helper'

class MeasuresControllerTest < ActionDispatch::IntegrationTest
  setup do
    @measure = FactoryBot.create(:measure)
    @pia = @measure.pia
  end

  test 'should get index' do
    get pia_measures_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should create measure' do
    assert_difference('Measure.count') do
      post pia_measures_url(@pia), params: { measure: {} }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 201
  end

  test 'should show measure' do
    get pia_measure_url(id: @measure.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should update measure' do
    patch pia_measure_url(id: @measure.id, pia_id: @pia.id), params: { measure: {} }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response 200
  end

  test 'should destroy measure' do
    assert_difference('Measure.count', -1) do
      delete pia_measure_url(id: @measure.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'rejects a measure for a missing pia' do
    post pia_measures_url(pia_id: 999_999_999), params: { measure: {} },
         headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json

    assert_response :unprocessable_entity
    assert response.parsed_body.key?('pia')
  end

  test 'reports a stale measure update' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    old_version = @measure.lock_version
    @measure.update!(title: 'Current')

    patch pia_measure_url(@pia, @measure), params: { measure: { title: 'Stale', lock_version: old_version } }, headers: headers, as: :json

    assert_response :conflict
    assert_equal 'Current', response.parsed_body.dig('errors', 'record', 'title')
  end

  test 'returns validation errors when a measure update is aborted' do
    callback = -> { errors.add(:base, 'Update rejected'); throw :abort }
    Measure.set_callback(:save, :before, callback)

    patch pia_measure_url(@pia, @measure), params: { measure: { title: 'Rejected' } },
                                            headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json

    assert_response :unprocessable_entity
    assert_includes response.parsed_body['base'], 'Update rejected'
    assert_not_equal 'Rejected', @measure.reload.title
  ensure
    Measure.skip_callback(:save, :before, callback)
  end
end
