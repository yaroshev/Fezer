package com.example.fezer.design

import android.content.Context
import android.util.AttributeSet
import android.view.LayoutInflater
import android.view.View
import androidx.core.content.ContextCompat
import androidx.core.content.res.use
import androidx.core.view.isVisible
import com.example.fezer.R
import com.example.fezer.databinding.ViewSectionCardBinding
import com.google.android.material.card.MaterialCardView

class SectionCardView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = com.google.android.material.R.attr.materialCardViewStyle
) : MaterialCardView(context, attrs, defStyleAttr) {

    private val binding = ViewSectionCardBinding.inflate(LayoutInflater.from(context), this, true)

    init {
        radius = resources.getDimension(R.dimen.fezer_card_corner)
        cardElevation = resources.getDimension(R.dimen.fezer_card_elevation)
        setCardBackgroundColor(ContextCompat.getColor(context, R.color.fezer_surface))
        strokeWidth = resources.getDimensionPixelSize(R.dimen.fezer_card_stroke_width)
        strokeColor = ContextCompat.getColor(context, R.color.fezer_outline)
        isClickable = false
        isFocusable = false
        useCompatPadding = true
        foreground = ContextCompat.getDrawable(context, R.drawable.selector_card_foreground)

        context.obtainStyledAttributes(attrs, R.styleable.SectionCardView).use { typedArray ->
            title = typedArray.getString(R.styleable.SectionCardView_sectionTitle)
            subtitle = typedArray.getString(R.styleable.SectionCardView_sectionSubtitle)
        }
    }

    var title: String?
        get() = binding.titleView.text?.toString()
        set(value) {
            binding.titleView.text = value
        }

    var subtitle: String?
        get() = binding.subtitleView.text?.toString()
        set(value) {
            binding.subtitleView.isVisible = !value.isNullOrBlank()
            binding.subtitleView.text = value
        }

    fun setContent(view: View) {
        binding.contentContainer.removeAllViews()
        binding.contentContainer.addView(view)
    }

    fun addContent(view: View) {
        binding.contentContainer.addView(view)
    }
}

