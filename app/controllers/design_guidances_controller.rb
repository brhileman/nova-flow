# frozen_string_literal: true

class DesignGuidancesController < ApplicationController
  before_action :set_request
  before_action :find_or_build_guidance, only: [ :autosave, :upload_images ]

  # POST /requests/:request_id/design_guidance
  def create
    @design_guidance = @request.build_design_guidance(design_guidance_params)
    @design_guidance.user = current_user
    @design_guidance.provided_by = current_user&.name || "Web User"

    if @design_guidance.save
      redirect_to @request, notice: "Design guidance saved successfully."
    else
      redirect_to @request, alert: "Failed to save design guidance: #{@design_guidance.errors.full_messages.join(', ')}"
    end
  end

  # PATCH /requests/:request_id/design_guidance
  def update
    @design_guidance = @request.design_guidance || @request.build_design_guidance

    # Handle image attachments - append new images if any
    if params[:design_guidance][:images].present?
      params[:design_guidance][:images].each do |image|
        @design_guidance.images.attach(image) if image.present?
      end
    end

    # Update other attributes
    if @design_guidance.update(design_guidance_params.except(:images))
      redirect_to @request, notice: "Design guidance updated successfully."
    else
      redirect_to @request, alert: "Failed to update design guidance: #{@design_guidance.errors.full_messages.join(', ')}"
    end
  end

  # PATCH /requests/:request_id/design_guidance/autosave
  # Auto-saves specifications text and figma links via JSON
  def autosave
    # Update specifications if provided
    if params.key?(:specifications)
      @design_guidance.specifications = params[:specifications]
    end

    # Handle figma links if provided
    if params.key?(:figma_links)
      sync_figma_links(params[:figma_links])
    end

    if @design_guidance.save
      render json: { success: true, saved_at: Time.current.iso8601 }
    else
      render json: { success: false, error: @design_guidance.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  # POST /requests/:request_id/design_guidance/upload_images
  # Auto-uploads images via multipart form data
  def upload_images
    @design_guidance.save! if @design_guidance.new_record?

    images = params[:images]
    unless images.present?
      return render json: { success: false, error: "No images provided" }, status: :unprocessable_entity
    end

    attached_count = 0
    images.each do |image|
      next unless image.present?
      @design_guidance.images.attach(image)
      attached_count += 1
    end

    # Return info about newly uploaded images for UI update
    new_images = @design_guidance.images.last(attached_count)
    image_data = new_images.map do |img|
      { id: img.id, url: url_for(img), filename: img.filename.to_s }
    end

    render json: { success: true, images: image_data, saved_at: Time.current.iso8601 }
  end

  private

  def set_request
    @request = Request.find(params[:request_id])
  end

  def find_or_build_guidance
    @design_guidance = @request.design_guidance || @request.build_design_guidance
    @design_guidance.user ||= current_user
    @design_guidance.provided_by ||= current_user&.name || "Web User"
  end

  # Sync figma links from auto-save payload
  # Expects an array of { id, url, description, position, _destroy }
  def sync_figma_links(links_data)
    return if links_data.blank?

    links_data.each do |link_data|
      link_data = link_data.permit(:id, :url, :description, :position, :_destroy) if link_data.respond_to?(:permit)

      if link_data[:id].present?
        # Update or destroy existing link
        link = @design_guidance.figma_links.find_by(id: link_data[:id])
        next unless link

        if link_data[:_destroy].to_s == "1"
          link.destroy
        else
          link.update(url: link_data[:url], description: link_data[:description], position: link_data[:position])
        end
      elsif link_data[:url].present?
        # Create new link
        @design_guidance.figma_links.build(
          url: link_data[:url],
          description: link_data[:description],
          position: link_data[:position] || @design_guidance.figma_links.size
        )
      end
    end
  end

  def design_guidance_params
    params.require(:design_guidance).permit(
      :specifications,
      images: [],
      figma_links_attributes: [ :id, :url, :description, :position, :_destroy ]
    )
  end
end
