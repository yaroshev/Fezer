package com.example.fezer.ui.clockin

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

data class EquipmentItem(
    val id: String,
    val name: String,
    val icon: ImageVector,
    val isRequired: Boolean
)

@Composable
fun ConfirmEquipmentView(
    isEquipped: Boolean,
    onEquippedChanged: (Boolean) -> Unit,
    onComplete: () -> Unit,
    modifier: Modifier = Modifier
) {
    var selectedItems by remember { mutableStateOf(setOf<String>()) }
    
    val safetyItems = remember {
        listOf(
            EquipmentItem("helmet", "Safety Helmet", Icons.Default.Security, true),
            EquipmentItem("vest", "Safety Vest", Icons.Default.Person, true),
            EquipmentItem("boots", "Safety Boots", Icons.Default.DirectionsWalk, true),
            EquipmentItem("gloves", "Safety Gloves", Icons.Default.PanTool, false),
            EquipmentItem("glasses", "Safety Glasses", Icons.Default.Visibility, false),
            EquipmentItem("tools", "Required Tools", Icons.Default.Build, true)
        )
    }
    
    val allRequiredItemsSelected = remember(selectedItems) {
        val requiredItems = safetyItems.filter { it.isRequired }.map { it.id }
        requiredItems.all { selectedItems.contains(it) }
    }
    
    LaunchedEffect(allRequiredItemsSelected) {
        onEquippedChanged(allRequiredItemsSelected)
    }
    
    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp)
    ) {
        // Header
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text(
                text = "Safety Check",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold
                ),
                textAlign = TextAlign.Center
            )
            
            Text(
                text = "Confirm you have all required safety equipment",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center
            )
        }
        
        // Equipment Checklist
        LazyColumn(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            items(safetyItems) { item ->
                EquipmentRow(
                    item = item,
                    isSelected = selectedItems.contains(item.id),
                    onToggle = {
                        selectedItems = if (selectedItems.contains(item.id)) {
                            selectedItems - item.id
                        } else {
                            selectedItems + item.id
                        }
                    }
                )
            }
        }
        
        // Warning for required items
        if (!allRequiredItemsSelected) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = Icons.Default.Warning,
                    contentDescription = null,
                    tint = Color(0xFFFF9800),
                    modifier = Modifier.size(20.dp)
                )
                
                Spacer(modifier = Modifier.width(8.dp))
                
                Text(
                    text = "All items marked with * are required",
                    style = MaterialTheme.typography.bodySmall,
                    color = Color(0xFFFF9800)
                )
            }
        }
        
        // Complete Button
        Button(
            onClick = onComplete,
            enabled = allRequiredItemsSelected,
            modifier = Modifier
                .fillMaxWidth()
                .height(56.dp),
            shape = RoundedCornerShape(16.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = if (allRequiredItemsSelected) Color(0xFF4CAF50) else Color.Gray,
                contentColor = Color.White
            )
        ) {
            Text(
                text = "Start Work",
                style = MaterialTheme.typography.titleMedium.copy(
                    fontWeight = FontWeight.SemiBold
                )
            )
        }
    }
}

@Composable
private fun EquipmentRow(
    item: EquipmentItem,
    isSelected: Boolean,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier
) {
    Card(
        modifier = modifier
            .fillMaxWidth()
            .clickable { onToggle() },
        shape = RoundedCornerShape(12.dp),
        colors = CardDefaults.cardColors(
            containerColor = if (isSelected) Color(0xFF4CAF50) else MaterialTheme.colorScheme.surfaceVariant
        ),
        border = if (isSelected) {
            androidx.compose.foundation.BorderStroke(
                width = 2.dp,
                color = Color(0xFF4CAF50)
            )
        } else null
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            // Equipment Icon
            Box(
                modifier = Modifier
                    .size(45.dp)
                    .clip(CircleShape)
                    .background(
                        if (isSelected) Color.White else Color(0xFF2196F3).copy(alpha = 0.1f)
                    ),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = item.icon,
                    contentDescription = null,
                    tint = if (isSelected) Color(0xFF4CAF50) else Color(0xFF2196F3),
                    modifier = Modifier.size(24.dp)
                )
            }
            
            // Equipment Info
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    Text(
                        text = item.name,
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontWeight = FontWeight.SemiBold,
                            color = if (isSelected) Color.White else MaterialTheme.colorScheme.onSurface
                        )
                    )
                    
                    if (item.isRequired) {
                        Text(
                            text = "*",
                            style = MaterialTheme.typography.titleMedium.copy(
                                fontWeight = FontWeight.Bold,
                                color = Color.Red
                            )
                        )
                    }
                }
                
                Text(
                    text = if (item.isRequired) "Required" else "Optional",
                    style = MaterialTheme.typography.bodySmall,
                    color = if (isSelected) Color.White.copy(alpha = 0.8f) else MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            
            // Selection Indicator
            Icon(
                imageVector = if (isSelected) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked,
                contentDescription = null,
                tint = if (isSelected) Color.White else Color.Gray,
                modifier = Modifier.size(24.dp)
            )
        }
    }
}
