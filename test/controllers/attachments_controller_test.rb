require 'test_helper'

class AttachmentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @attachment = FactoryBot.create(:attachment)
    @pia = @attachment.pia
  end

  test 'should get index' do
    get pia_attachments_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test "should create attachment" do
    assert_difference('Attachment.count') do
      post pia_attachments_url(@pia),
           params: { attachment: { file: Rack::Test::UploadedFile.new(Rails.root.join('test', 'fixtures', 'files', 'test_file.txt')) } },
           headers: { 'Authorization' => "Bearer #{doorkeeper_token}" },
           as: :json
    end

    assert_response 201
  end

  test 'should show attachment' do
    get pia_attachment_url(id: @attachment.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    assert_response :success
  end

  test 'should destroy attachment' do
    assert_difference('Attachment.count', -1) do
      delete pia_attachment_url(id: @attachment.id, pia_id: @pia.id), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json
    end

    assert_response 204
  end

  test 'returns the signed attachment for the pia' do
    signed = FactoryBot.create(:attachment, :signed, pia: @pia)

    get signed_pia_attachments_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_response :success
    assert_equal signed.id, response.parsed_body['id']
  end

  test 'returns null when the pia has no signed attachment' do
    get signed_pia_attachments_url(@pia), headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }

    assert_response :success
    assert_equal 'null', response.body
  end

  test 'updates the comment and removes the file' do
    assert @attachment.file.attached?

    patch pia_attachment_url(@pia, @attachment), params: { attachment: { comment: 'Updated' } },
                                                 headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json

    assert_response :no_content
    assert_equal 'Updated', @attachment.reload.comment
    assert_not @attachment.file.attached?
  end

  test 'rejects an attachment for a missing pia' do
    post pia_attachments_url(pia_id: 999_999_999), params: { attachment: {} },
         headers: { 'Authorization' => "Bearer #{doorkeeper_token}" }, as: :json

    assert_response :unprocessable_entity
    assert response.parsed_body.key?('pia')
  end
end
