package com.example.fezer.design

import android.content.Context
import android.graphics.drawable.Drawable
import android.util.AttributeSet
import android.view.LayoutInflater
import androidx.core.content.ContextCompat
import androidx.core.content.res.use
import androidx.core.graphics.drawable.DrawableCompat
import androidx.core.view.isVisible
import com.example.fezer.R
import com.example.fezer.databinding.ViewNavigateRowButtonBinding
import com.google.android.material.card.MaterialCardView

class NavigateRowButtonView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = com.google.android.material.R.attr.materialCardViewStyle
) : MaterialCardView(context, attrs, defStyleAttr) {

    private val binding = ViewNavigateRowButtonBinding.inflate(LayoutInflater.from(context), this, true)

    init {
        radius = resources.getDimension(R.dimen.fezer_card_corner)
        cardElevation = resources.getDimension(R.dimen.fezer_card_elevation)
        setCardBackgroundColor(ContextCompat.getColor(context, R.color.fezer_surface))
        strokeWidth = resources.getDimensionPixelSize(R.dimen.fezer_card_stroke_width)
        strokeColor = ContextCompat.getColor(context, R.color.fezer_outline)
        isClickable = true
        isFocusable = true
        useCompatPadding = true
        foreground = ContextCompat.getDrawable(context, R.drawable.selector_card_foreground)

        context.obtainStyledAttributes(attrs, R.styleable.NavigateRowButtonView).use { typedArray ->
            title = typedArray.getString(R.styleable.NavigateRowButtonView_navigateTitle)
            subtitle = typedArray.getString(R.styleable.NavigateRowButtonView_navigateSubtitle)

            val iconRes = typedArray.getResourceId(R.styleable.NavigateRowButtonView_navigateIcon, 0)
            if (iconRes != 0) {
                icon = ContextCompat.getDrawable(context, iconRes)
            }

            val accentColor = typedArray.getColor(
                R.styleable.NavigateRowButtonView_navigateAccentColor,
                ContextCompat.getColor(context, R.color.fezer_primary)
            )
            setAccentColor(accentColor)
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

    var icon: Drawable?
        get() = binding.iconView.drawable
        set(value) {
            if (value == null) {
                binding.iconView.isVisible = false
            } else {
                binding.iconView.isVisible = true
                binding.iconView.setImageDrawable(value)
            }
        }

    fun setAccentColor(color: Int) {
        binding.iconView.background?.let { drawable ->
            drawable.mutate()
            DrawableCompat.setTint(drawable, color)
        }
        binding.iconView.imageTintList = ContextCompat.getColorStateList(context, R.color.fezer_on_primary)
    }
}

