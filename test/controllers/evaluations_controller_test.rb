require 'test_helper'

class EvaluationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @evaluation = FactoryBot.create(:evaluation)
    @pia = @evaluation.pia
  end

  test 'should get index' do
    get pia_evaluations_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should create evaluation' do
    assert_difference('Evaluation.count') do
      post pia_evaluations_url(@pia), params: { evaluation: { reference_to: '1.1.2', evaluation_infos: '{}' } }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 201
  end

  test 'should show evaluation' do
    get pia_evaluation_url(id: @evaluation.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should update evaluation' do
    patch pia_evaluation_url(id: @evaluation.id, pia_id: @pia.id), params: { evaluation: {} }, headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response 200
  end

  test 'should destroy eva' do
    assert_difference('Evaluation.count', -1) do
      delete pia_evaluation_url(id: @evaluation.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'filters evaluations by reference' do
    get pia_evaluations_url(@pia), params: { reference_to: @evaluation.reference_to },
                                   headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_response :success
    assert_equal @evaluation.id, response.parsed_body['id']
  end

  test 'rejects evaluations without a reference' do
    headers = { 'Authorization' => "Bearer #{doorkeeper_token}" }
    post pia_evaluations_url(@pia), params: { evaluation: { reference_to: '' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert response.parsed_body.key?('reference_to')

    patch pia_evaluation_url(@pia, @evaluation), params: { evaluation: { reference_to: '' } }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_not_empty @evaluation.reload.reference_to
  end

  test 'resets global status when a section is marked unfinished' do
    @evaluation.update!(global_status: 2)
    patch pia_evaluation_url(@pia, @evaluation),
          params: { evaluation: { status: 1, evaluation_infos: '{}' } },
          headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json

    assert_response :success
    assert_equal 0, @evaluation.reload.global_status
  end
end
